# Recording the demo GIFs

The GIFs in `docs/images` come from the example apps. No device or screen recording is needed:

```sh
tool/demos/record.sh                     # all of them, about two minutes
tool/demos/record.sh demo_async_submit   # only one
```

It needs `ffmpeg`. On a system other than macOS, set `RECORD_MONO_FONT` to a monospaced font file.

Each GIF is a scenario in [`tool/demos/test/demos_test.dart`](tool/demos/test/demos_test.dart). CI runs the same scenarios as ordinary tests, so a demo that stops working or overflows fails the build.

- Keep the file names. The READMEs on pub.dev, also those of older versions, load the GIFs from the `main` branch.
- The script also copies them to `packages/*/screenshots`, which pub.dev shows next to each package.
