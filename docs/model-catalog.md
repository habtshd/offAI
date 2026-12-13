# OffAI model catalogue and local storage

OffAI's model catalogue records metadata and paths; model weights are stored
separately from the catalogue JSON.

## Catalogue metadata

Each model entry stores a stable app ID, display name, local GGUF file path,
file size in bytes, model kind (chat or embedding), and optional architecture,
parameter count, quantization, context length, and registration timestamp.

Chat and embedding models are exposed separately so an embedding model such as
Nomic Embed is not presented as a normal chat-generation model.

## Persistent catalogue

FileModelCatalogStore reads and writes the versioned catalogue JSON. Its caller
supplies an app-private file path, keeping platform directory lookup outside
the domain layer. Missing catalogue files produce an empty catalogue;
malformed or unsupported JSON is reported rather than silently discarded.

The store writes a temporary file beside the target and renames it into place.
The app should use an app-private directory and should not store the catalogue
inside a user-selected removable location.

## GGUF import

LocalModelImporter validates the .gguf extension and source existence, copies
the file into a managed model directory, checks the copied byte count, and
registers its metadata. If registration fails, the copied file is removed.
Existing filenames are preserved where possible; collisions receive a suffix.

The importer currently accepts a readable filesystem path. Android's Storage
Access Framework picker integration is a separate platform step: Android
document providers may return content URIs rather than filesystem paths. The
future Android adapter must read from the selected URI and copy its stream into
the managed directory. Do not convert a content URI into a guessed path.

## Storage and memory

Model files can be several gigabytes, so importing requires enough free disk
space for a second copy. The source file is not deleted. File size alone does
not determine runtime RAM use: inference context, KV cache, compute buffers,
and Android itself also consume memory. Compatibility checks must use runtime
measurements and device memory, not file size alone.
