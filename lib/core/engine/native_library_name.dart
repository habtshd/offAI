/// Picks the fastest packaged engine that every CPU core supports.
///
/// [cpuInfo] is the text of /proc/cpuinfo. Running an engine that uses missing
/// instructions would crash the app, so unknown devices get the basic one.
String nativeLibraryName(String cpuInfo) {
  final cores = cpuInfo
      .split('\n')
      .where((line) => line.startsWith('Features'))
      .map((line) => line.split(':').last.trim().split(RegExp(r'\s+')).toSet())
      .toList();
  bool all(List<String> features) =>
      cores.isNotEmpty && cores.every((core) => core.containsAll(features));

  if (all(['asimddp', 'asimdhp', 'i8mm'])) return 'liboffai_native_i8mm.so';
  if (all(['asimddp', 'asimdhp'])) return 'liboffai_native_dotprod.so';
  return 'liboffai_native.so';
}
