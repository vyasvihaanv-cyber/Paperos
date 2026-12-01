import os
import zipfile

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PLUGIN_DIR = os.path.join(PROJECT_ROOT, "paperos.koplugin")
DIST_DIR = os.path.join(PROJECT_ROOT, "dist")
ZIP_PATH = os.path.join(DIST_DIR, "paperos.koplugin.zip")
RELEASE_ZIP_PATH = os.path.join(DIST_DIR, "AeraOS-release.zip")
README_PATH = os.path.join(PROJECT_ROOT, "README.md")
LICENSE_PATH = os.path.join(PROJECT_ROOT, "LICENSE.md")


def main():
    os.makedirs(DIST_DIR, exist_ok=True)
    written = []
    with zipfile.ZipFile(ZIP_PATH, "w", compression=zipfile.ZIP_DEFLATED) as zf, \
         zipfile.ZipFile(RELEASE_ZIP_PATH, "w", compression=zipfile.ZIP_DEFLATED) as rzf:
        for root, _, files in os.walk(PLUGIN_DIR):
            for fname in sorted(files):
                if fname.endswith((".pyc", ".tmp")) or fname.startswith("."):
                    continue
                full_path = os.path.join(root, fname)
                rel = os.path.relpath(full_path, PROJECT_ROOT).replace("\\", "/")
                assert rel.startswith("paperos.koplugin/"), f"Unexpected zip path: {rel}"
                zf.write(full_path, arcname=rel)
                rzf.write(full_path, arcname=rel)
                written.append(rel)
        extra = 0
        if os.path.exists(README_PATH):
            rzf.write(README_PATH, arcname="README.md")
            extra += 1
        if os.path.exists(LICENSE_PATH):
            rzf.write(LICENSE_PATH, arcname="LICENSE.md")
            extra += 1

    print(f"Created {ZIP_PATH} with {len(written)} entries.")
    print(f"Created {RELEASE_ZIP_PATH} with {len(written) + extra} entries (includes README.md + LICENSE.md).")


if __name__ == "__main__":
    main()
