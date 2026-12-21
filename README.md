# X-Canvas Shmup

Godot 4.7 customizable arcade shoot-'em-up.

## Sprite editor

The new standalone sprite editor is based on Pixelorama v1.2.4 and lives in `tools/pixelorama` as a Git submodule. It is a separate Godot project; open `tools/pixelorama/project.godot` with Godot 4.7.

Clone with the editor source included:

```sh
git clone --recurse-submodules https://github.com/Nicozero/x-canvas-shmup.git
```

Or initialize it after cloning:

```sh
git submodule update --init --recursive
```

See [tools/README.md](tools/README.md) and [tools/PIXELORAMA_EDITOR.md](tools/PIXELORAMA_EDITOR.md) for details.

The previous in-game editor remains untouched as an archived fallback. The new editor does not depend on its code.
