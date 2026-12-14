# Native port

Can DiCoW run inside the Mac app, in Swift, with the same text as the Python version?

It uses [MLX Swift](https://github.com/ml-explore/mlx-swift) (MIT). DiCoW v3.3 is Whisper large-v3 turbo with one addition: before the encoder and before each of its 32 layers, every moment in time is scaled and shifted by who is speaking then (silence, me, others, or both). The decoder is plain Whisper. So the model is small enough to write out directly, in `Sources/DiCoW`, without another Whisper package.

```sh
bench/.venv/bin/python directions/native-port/convert.py      # weights, from models/dicow
directions/native-port/build.sh                               # prints where the program is
LOCKBENCH=<lockbench> bench/.venv/bin/python directions/native-port/compare.py <dicow-native>
```

Yes. Results are in [native-port](../../results/native-port.md), and the app uses it.
