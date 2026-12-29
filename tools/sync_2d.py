"""Traz para a versão 3D o que a versão 2D ganhou, mesmo sem commit.

  python tools/sync_2d.py            mostra o que mudaria
  python tools/sync_2d.py --apply    aplica

A pasta do 2D é só lida: o retrato dela usa um índice temporário do Git, sem
tocar no índice, na branch nem nos arquivos de quem trabalha lá. Cada arquivo é
mesclado em três vias (última sincronização, 2D atual, 3D atual):
  - igual ao da última sincronização aqui: recebe a versão nova;
  - alterado dos dois lados: mescla linha a linha; conflito real NÃO é gravado,
    a proposta fica em build/sync_2d/ para resolver à mão;
  - apagado no 2D e alterado aqui: fica, com aviso.
O ponto de partida fica em refs/sync2d/last (não é uma branch).
"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
REF = "refs/sync2d/last"


def git(*a, cwd=HERE, env=None, data=None, ok=(0,)):
    r = subprocess.run(["git", *a], cwd=cwd, env=env, input=data, capture_output=True)
    if r.returncode not in ok:
        raise SystemExit(f"git {' '.join(a)}: {r.stderr.decode('utf8', 'replace')}")
    return r.stdout


def find_2d():
    for block in git("worktree", "list", "--porcelain").decode("utf8").split("\n\n"):
        path = block.splitlines()[0][9:] if block.startswith("worktree ") else ""
        if path and os.path.normcase(os.path.normpath(path)) != os.path.normcase(HERE):
            return path
    raise SystemExit("não achei a pasta da versão 2D em git worktree list")


def snapshot(src):
    """Árvore Git com o estado atual da pasta 2D (inclui arquivos novos, respeita o .gitignore)."""
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=os.path.join(tmp, "index"))
        git("read-tree", "HEAD", cwd=src, env=env)
        git("add", "-A", cwd=src, env=env)
        return git("write-tree", cwd=src, env=env).decode().strip()


def blob(tree, path):
    return git("show", f"{tree}:{path}")


def norm(b):
    return b.replace(b"\r\n", b"\n")


def main():
    apply = "--apply" in sys.argv
    src = find_2d()
    has = subprocess.run(["git", "rev-parse", "-q", "--verify", REF + "^{tree}"], cwd=HERE, capture_output=True)
    base = has.stdout.decode().strip() if has.returncode == 0 else git("merge-base", "HEAD", git("rev-parse", "HEAD", cwd=src).decode().strip()).decode().strip() + "^{tree}"
    new = snapshot(src)
    raw = git("diff", "--name-status", "--no-renames", "-z", base, new).decode("utf8").split("\0")
    changes = list(zip(raw[0::2], raw[1::2]))
    count = {"igual": 0, "copiado": 0, "mesclado": 0, "removido": 0, "conflito": 0}
    for st, path in changes:
        if path.startswith("docs/images/") and path.endswith(".import"):
            continue
        dest = os.path.join(HERE, path)
        mine = open(dest, "rb").read() if os.path.exists(dest) else None
        old = None if st == "A" else blob(base, path)
        if st == "D":
            what = "removido" if mine is None or norm(mine) == norm(old) else "conflito"
            if what == "removido" and mine is not None and apply:
                os.remove(dest)
            result = None
        else:
            theirs = blob(new, path)
            if mine is not None and norm(mine) == norm(theirs):
                what, result = "igual", None
            elif mine is None or (old is not None and norm(mine) == norm(old)):
                what, result = "copiado", theirs
            elif b"\0" in theirs[:8000]:
                what, result = "conflito", theirs
            else:
                with tempfile.TemporaryDirectory() as tmp:
                    names = []
                    for n, d in (("3d", mine), ("base", old or b""), ("2d", theirs)):
                        names.append(os.path.join(tmp, n))
                        open(names[-1], "wb").write(norm(d))
                    r = subprocess.run(["git", "merge-file", "-p", "-L", "3D", "-L", "base", "-L", "2D", *names], capture_output=True)
                what, result = ("mesclado" if r.returncode == 0 else "conflito"), r.stdout
        count[what] += 1
        if what != "igual":
            print(f"  {what:9} {path}")
        if apply and result is not None:
            out = os.path.join(HERE, "build", "sync_2d", path) if what == "conflito" else dest
            os.makedirs(os.path.dirname(out), exist_ok=True)
            open(out, "wb").write(result)
    print(", ".join(f"{v} {k}" for k, v in count.items() if v) or "nada novo no 2D")
    if apply:
        env = dict(os.environ, GIT_AUTHOR_NAME="sync", GIT_AUTHOR_EMAIL="sync@local", GIT_COMMITTER_NAME="sync", GIT_COMMITTER_EMAIL="sync@local")
        git("update-ref", REF, git("commit-tree", new, "-m", "retrato da versao 2D", env=env).decode().strip())
        if count["conflito"]:
            print("conflitos em build/sync_2d/: resolva à mão")
            sys.exit(1)
    elif changes:
        print("(simulação; use --apply para gravar)")


if __name__ == "__main__":
    main()
