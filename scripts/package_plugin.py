import os
import zipfile

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PLUGIN_DIR = os.path.join(PROJECT_ROOT, "paperos.koplugin")
DIST_DIR = os.path.join(PROJECT_ROOT, "dist")
ZIP_PATH = os.path.join(DIST_DIR, "paperos.koplugin.zip")


def main():
    os.makedirs(DIST_DIR, exist_ok=True)
    written = []
    with zipfile.ZipFile(ZIP_PATH, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for root, _, files in os.walk(PLUGIN_DIR):
            for fname in sorted(files):
                if fname.endswith((".pyc", ".tmp")) or fname.startswith("."):
                    continue
                full_path = os.path.join(root, fname)
                rel = os.path.relpath(full_path, PROJECT_ROOT).replace("\\", "/")
                assert rel.startswith("paperos.koplugin/"), f"Unexpected zip path: {rel}"
                zf.write(full_path, arcname=rel)
                written.append(rel)

    print(f"Created {ZIP_PATH} with {len(written)} entries:")
    for entry in written:
        print(f"  {entry}")


if __name__ == "__main__":
    main()
