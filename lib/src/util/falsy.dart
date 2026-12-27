/// Whether [value] means "off" in the ChordPro format: empty, `0`, `off`,
/// `false`, `null`, `no` or `none`, in any letter case. Every other value
/// means "on".
///
/// Returns `false` for `null`, which stands for a value that is not there.
/// Spec: https://www.chordpro.org/chordpro/key_value_pairs/
bool isFalsy(String? value) {
  if (value == null) return false;
  final v = value.trim().toLowerCase();
  return v.isEmpty ||
      v == '0' ||
      v == 'false' ||
      v == 'null' ||
      v == 'no' ||
      v == 'none' ||
      v == 'off';
}
