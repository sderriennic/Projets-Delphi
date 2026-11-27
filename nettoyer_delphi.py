"""
Supprime, dans un dossier et tous ses sous-dossiers, les fichiers dont
l'extension est .local, .stat, .identcache, .dcu ou .rsm.

Usage :
    python nettoyer_delphi.py [dossier] [--dry-run]

- sans dossier : utilise le dossier courant
- --dry-run (ou -n) : affiche les fichiers sans les supprimer
"""
import sys
from pathlib import Path

EXTENSIONS = {".local", ".stat", ".identcache", ".dcu", ".rsm", ".exe", ".bpl"}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    dry_run = any(a in ("--dry-run", "-n") for a in sys.argv[1:])
    racine = Path(args[0]) if args else Path.cwd()

    if not racine.is_dir():
        print(f"Dossier introuvable : {racine}")
        sys.exit(1)

    supprimes = erreurs = 0
    for f in racine.rglob("*"):
        if f.is_file() and f.suffix.lower() in EXTENSIONS:
            try:
                if not dry_run:
                    f.unlink()
                print(("[simulation] " if dry_run else "Supprimé : ") + str(f))
                supprimes += 1
            except OSError as e:
                print(f"ERREUR : {f} ({e})")
                erreurs += 1

    print(f"\n{supprimes} fichier(s) {'trouvé(s)' if dry_run else 'supprimé(s)'}, {erreurs} erreur(s).")


if __name__ == "__main__":
    main()
