# Editor document tests

Run from the repository root with Godot 4.7:

```sh
godot --headless --path . --script res://tests/editor_document_tests.gd
```

The script exits with status 0 when all assertions pass and status 1 when a
check fails. It covers layered JSON round trips, legacy project loading,
layer/frame buffer synchronization, canvas resizing, and document undo/redo.
