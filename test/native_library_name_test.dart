import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/engine/native_library_name.dart';

void main() {
  const basic = 'Features\t: fp asimd aes crc32';
  const dotprod = 'Features\t: fp asimd asimdhp asimddp';
  const i8mm = 'Features\t: fp asimd asimdhp asimddp i8mm bf16';

  test('picks the engine that matches the CPU', () {
    expect(nativeLibraryName(basic), 'liboffai_native.so');
    expect(nativeLibraryName(dotprod), 'liboffai_native_dotprod.so');
    expect(nativeLibraryName(i8mm), 'liboffai_native_i8mm.so');
  });

  test('uses only features that every core has', () {
    expect(nativeLibraryName('$i8mm\n\n$dotprod'), 'liboffai_native_dotprod.so');
    expect(nativeLibraryName('$i8mm\n\n$basic'), 'liboffai_native.so');
  });

  test('falls back to the basic engine when nothing is known', () {
    expect(nativeLibraryName(''), 'liboffai_native.so');
  });
}
