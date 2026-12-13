# Default model delivery

OffAI is designed to install one supported default model automatically. Users
should not need to browse for GGUF files or understand model formats.

## Download pipeline

`DefaultModelDownloader` streams the model directly to app-managed storage.
It does not buffer the complete model in RAM. The temporary `.part` file is
renamed to the final GGUF filename only after both the exact byte count and
SHA-256 checksum match the release manifest.

A `DefaultModelDownloadSpec` must contain:

- Stable model ID and display name
- HTTPS download URL
- Safe GGUF filename
- Exact expected byte count
- SHA-256 checksum
- Optional architecture, parameter count, quantization, and context metadata

The downloader deliberately does not contain a fabricated model URL or
checksum. Those values must come from the model release selected for OffAI.
The caller should register the returned file in `ModelCatalog` and persist
the catalogue only after the download succeeds.

## Current milestone boundary

This is the download and integrity-verification foundation. It does not yet
select a model release, provide a hosting endpoint, wire first-launch setup
into the app, or display download progress in the chat UI. Android app-private
storage path selection and lifecycle integration are the next integration
steps. Model downloads require internet on first setup; after successful
installation, inference can run offline.
