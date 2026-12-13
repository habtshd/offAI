# OffAI model catalogue

Phase 2E introduces a dependency-free model catalogue. It records metadata and
local paths; it does not move model weights, inspect GGUF tensor metadata, or
load a model into llama.cpp.

## Recorded metadata

Each model entry stores a stable app ID, display name, local GGUF path, file
size in bytes, model kind (chat or embedding), and optional architecture,
parameter count, quantization, context length, and registration timestamp.

The catalogue exposes separate chat and embedding lists. This prevents an
embedding model such as Nomic Embed from being offered as a normal chat model.

## Persistence format

The catalogue serializes its entries, selected model ID, and schema version.
The schema is versioned (currently version 1), allowing a future migration
instead of silently misreading older saved data.

The catalogue is currently an in-memory domain component. A later phase will
connect it to persistent app storage and an Android document picker / Storage
Access Framework flow.

## Android storage distinction

LM Studio's model library on a Windows PC is not automatically visible to an
Android app. To use a model on the phone, the user must transfer the GGUF file
to the phone and grant OffAI access to it. The future Android importer must
retain a usable URI or copy the file into OffAI-managed storage; a temporary
picker path must not be assumed to remain valid forever.

## Memory safety

A GGUF file's disk size is not its full runtime memory requirement. The
inference context, KV cache, compute buffers, native runtime, and Android
itself also use memory. The catalogue therefore does not mark a model as
phone-compatible based only on file size. Device-aware admission checks will
be added alongside runtime measurements and model metadata inspection.
