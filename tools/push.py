#!/usr/bin/env python3
"""把本目录推到 GitHub（只走 api.github.com，github.com 直连不通也能用）。

用法：
    GH_TOKEN=ghp_xxx python3 tools/push.py "初始提交"
    GH_TOKEN=ghp_xxx python3 tools/push.py --dry-run
    GH_TOKEN=ghp_xxx python3 tools/push.py --repo someone/other "msg"

说明：
    - 仓库不存在会自动创建（公开）
    - 已存在则把本地文件全部推上去，接在 main 分支最新提交后面
    - 不会删除远端已有的多余文件（严格同步请用 git push）
"""
from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

API = "https://api.github.com"
DEFAULT_REPO = "239239xyz/ponwrt-airoha"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def default_repo() -> str:
    """仓库目录下的 .target 优先（本地记录，不入库）。"""
    path = os.path.join(ROOT, ".target")
    if os.path.exists(path):
        name = open(path).read().strip()
        if "/" in name:
            return name
    return DEFAULT_REPO
SKIP_DIRS = {".git", "openwrt", "ponwrt", "work", "dl", "release", "node_modules", "__pycache__"}
SKIP_FILES = {"release-notes.md", ".token"}
KEEP_DOTFILES = {".gitignore", ".gitattributes", ".editorconfig"}


def token() -> str:
    tok = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if not tok:
        path = os.path.join(ROOT, ".token")
        if os.path.exists(path):
            tok = open(path).read().strip()
    if not tok:
        sys.exit("缺少令牌：设置环境变量 GH_TOKEN，或把令牌写进 .token（已被 .gitignore 忽略）")
    return tok


def call(tok: str, method: str, url: str, data=None):
    body = json.dumps(data).encode() if data is not None else None
    req = urllib.request.Request(
        url,
        data=body,
        method=method,
        headers={
            "User-Agent": "ponwrt-airoha-push",
            "Accept": "application/vnd.github+json",
            "Authorization": "Bearer " + tok,
            "Content-Type": "application/json",
        },
    )
    for attempt in range(1, 5):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", "replace")[:300]
            # 空仓库查 refs 会返回 409 "Git Repository is empty."
            if exc.code in (404, 409) and method == "GET":
                return None
            if exc.code in (401, 403):
                sys.exit(f"HTTP {exc.code}：令牌无效或没有权限 → {detail}")
            print(f"HTTP {exc.code} {detail}（第 {attempt} 次）")
            if attempt == 4:
                raise
            time.sleep(2 * attempt)
        except Exception as exc:  # 网络抖动
            print(f"重试 {type(exc).__name__}（第 {attempt} 次）")
            if attempt == 4:
                raise
            time.sleep(2 * attempt)
    raise RuntimeError(url)


def collect() -> list[tuple[str, bytes, bool]]:
    files: list[tuple[str, bytes, bool]] = []
    for dirpath, dirnames, filenames in os.walk(ROOT):
        at_root = os.path.abspath(dirpath) == ROOT
        keep = []
        for d in sorted(dirnames):
            if d in SKIP_DIRS:
                continue
            if at_root and d.startswith(".") and d != ".github":
                continue
            keep.append(d)
        dirnames[:] = keep

        for name in sorted(filenames):
            if name in SKIP_FILES:
                continue
            if name.startswith(".") and name not in KEEP_DOTFILES:
                continue
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
            with open(full, "rb") as fh:
                payload = fh.read()
            executable = os.access(full, os.X_OK)  # 保留可执行位（uci-defaults 需要）
            files.append((rel, payload, executable))
    return files


def ensure_repo(tok: str, repo: str) -> None:
    if call(tok, "GET", f"{API}/repos/{repo}") is not None:
        return
    owner, _, name = repo.partition("/")
    me = call(tok, "GET", f"{API}/user")
    if me["login"].lower() != owner.lower():
        sys.exit(f"仓库 {repo} 不存在，且当前令牌用户 {me['login']} 无权在 {owner} 下创建")
    print(f"创建仓库 {repo}")
    call(tok, "POST", f"{API}/user/repos", {
        "name": name,
        "description": "PonWrt Airoha AN7581/AN7583 光猫固件云编译",
        "homepage": "https://github.com/pbs05/ponwrt",
        "private": False,
        "auto_init": False,
        "has_issues": True,
        "has_wiki": False,
    })
    time.sleep(2)


def seed_empty_repo(tok: str, repo: str) -> None:
    """空仓库不能直接建 blob/tree，先用 Contents API 打一个占位提交。"""
    call(tok, "PUT", f"{API}/repos/{repo}/contents/.seed", {
        "message": "初始化仓库",
        "content": base64.b64encode(b"ponwrt-airoha\n").decode(),
    })
    time.sleep(1)


def main() -> None:
    argv = sys.argv[1:]
    dry_run = "--dry-run" in argv
    repo = default_repo()
    words: list[str] = []
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg == "--dry-run":
            i += 1
        elif arg == "--repo":
            if i + 1 >= len(argv):
                sys.exit("--repo 后面要跟 owner/name")
            repo = argv[i + 1]
            i += 2
        else:
            words.append(arg)
            i += 1
    message = " ".join(words) or "update ponwrt-airoha"

    files = collect()
    print(f"待推送 {len(files)} 个文件 → {repo}")
    for rel, payload, _ in files:
        print(f"  {rel}  {len(payload)}B")

    if dry_run:
        print("（dry-run，不实际推送）")
        return

    tok = token()
    ensure_repo(tok, repo)

    ref = call(tok, "GET", f"{API}/repos/{repo}/git/refs/heads/main")
    if ref is None:
        print("仓库还是空的，先打一个占位提交")
        seed_empty_repo(tok, repo)
        ref = call(tok, "GET", f"{API}/repos/{repo}/git/refs/heads/main")
    head = ref["object"]["sha"] if ref else None

    entries = []
    for rel, payload, executable in files:
        blob = call(tok, "POST", f"{API}/repos/{repo}/git/blobs", {
            "content": base64.b64encode(payload).decode(),
            "encoding": "base64",
        })
        entries.append({
            "path": rel,
            "mode": "100755" if executable else "100644",
            "type": "blob",
            "sha": blob["sha"],
        })

    tree = call(tok, "POST", f"{API}/repos/{repo}/git/trees", {"tree": entries})
    commit_payload = {"message": message, "tree": tree["sha"]}
    if head:
        commit_payload["parents"] = [head]
    commit = call(tok, "POST", f"{API}/repos/{repo}/git/commits", commit_payload)

    if head:
        call(tok, "PATCH", f"{API}/repos/{repo}/git/refs/heads/main", {"sha": commit["sha"]})
    else:
        call(tok, "POST", f"{API}/repos/{repo}/git/refs", {
            "ref": "refs/heads/main",
            "sha": commit["sha"],
        })
    print(f"已推送 {commit['sha'][:8]} → https://github.com/{repo}")


if __name__ == "__main__":
    main()
