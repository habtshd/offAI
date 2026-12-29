# Default model delivery

OffAI installs its default model automatically. Users do not need to browse
for GGUF files or manually import a model.

## Selected default model

- Model: Gemma 4 E2B, instruction-tuned, quantization-aware trained
- Quantization: UD-Q4_K_XL
- File: `gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf`
- Exact size: 2,620,370,976 bytes (about 2.44 GiB)
- Architecture: `gemma4`
- License: Apache-2.0
- Initial context target: 2,048 tokens
- Source: [unsloth/gemma-4-E2B-it-qat-GGUF](https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF), revision `66a399f68ddd113b06dff02fca9523e55465d11d`
- SHA-256: `e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889`

## Download pipeline

`DefaultModelDownloader` streams model bytes directly to an app-managed
temporary `.part` file. If a previous download was interrupted, it requests
the remaining bytes using HTTP Range, validates the server's Content-Range,
and appends only the missing portion. The final file is promoted only after
exact size and SHA-256 verification.

Before a new or resumed download, OffAI asks the native runtime for available
storage at the app's model directory. The preflight subtracts bytes already
saved in the partial file and reserves an additional 512 MiB safety margin.
If the check cannot be performed or space is insufficient, setup stops before
starting the network transfer and explains what the user needs to do.

The native storage query uses the platform filesystem API: `statvfs` on
Android/Linux and `GetDiskFreeSpaceEx` on Windows. It reports available
bytes to the calling app where supported.

## Remaining device work

The storage check is a preflight, not a guarantee: other apps can consume
space after the check, and Android storage policies can vary by device. The
native library must still be packaged and tested on physical Android devices.
