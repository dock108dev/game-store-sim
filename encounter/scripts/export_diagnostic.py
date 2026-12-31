"""Build test-only Web scenes without changing the playable preset or checkout."""
from pathlib import Path
import shutil
import subprocess
import tempfile


def export_diagnostic(source, output, godot, script_names, main_loop_type, test_names=()):
    source = Path(source).resolve()
    target = Path(output).resolve()
    if target.is_relative_to(source) or (target.exists() and any(target.iterdir())):
        raise ValueError("Choose a fresh output directory outside the project")
    target.mkdir(parents=True, exist_ok=True)

    def omit(directory, names):
        if Path(directory) == source / "first_person":
            return [n for n in names if n.startswith("test_") and n.removesuffix(".uid") not in test_names]
        return [n for n in names if n in {".godot", "evidence", "__pycache__", "scripts"}]

    with tempfile.TemporaryDirectory(prefix="shop-diagnostic-") as work:
        project = Path(work) / "encounter"
        shutil.copytree(source, project, ignore=omit)
        scripts = project / "scripts"
        scripts.mkdir()
        for name in script_names:
            shutil.copyfile(source / "scripts" / name, scripts / name)
        # Register only in the disposable project. Otherwise the playable
        # package keeps a class pointing at a deliberately excluded script.
        entry = scripts / script_names[0]
        entry.write_text(f"class_name {main_loop_type}\n" + entry.read_text())
        presets = project / "export_presets.cfg"
        filters = presets.read_text().replace("scripts/*,", "")
        if test_names:
            filters = filters.replace(",first_person/test*", "")
        presets.write_text(filters)
        (project / "empty.tscn").write_text('[gd_scene format=3]\n[node name="Diagnostic" type="Node"]\n')
        settings = project / "project.godot"
        main = 'run/main_scene="res://first_person/shop.tscn"'
        config = settings.read_text()
        if config.count(main) != 1:
            raise ValueError("Shop main scene changed")
        settings.write_text(config.replace(
            main, f'run/main_scene="res://empty.tscn"\nrun/main_loop_type="{main_loop_type}"'))
        command = [str(godot), "--headless", "--path", str(project)]
        subprocess.run(command + ["--editor", "--import", "--quit"], check=True)
        index = target / "index.html"
        subprocess.run(command + ["--export-release", "Shop Web", str(index)], check=True)
        return index
