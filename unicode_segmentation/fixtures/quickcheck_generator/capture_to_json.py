"""Convert a successful capture run's scalar output to the V replay fixture."""
import collections
import hashlib
import json
from pathlib import Path
import sys

capture = Path(sys.argv[1])
destination = Path(__file__).resolve().parent.parent / 'quickcheck_inputs.jsonl'
properties = {
    'quickcheck_forward_reverse_graphemes_extended',
    'quickcheck_forward_reverse_graphemes_legacy',
    'quickcheck_join_graphemes',
    'quickcheck_forward_reverse_words',
    'quickcheck_join_words',
}
rows = []
counts = collections.Counter()
for line in capture.read_text().splitlines():
    name, scalar_text = line.split('\t', 1)
    assert name in properties, name
    scalars = [int(value, 16) for value in scalar_text.split()]
    assert all(0 <= cp <= 0x10ffff and not 0xd800 <= cp <= 0xdfff for cp in scalars)
    text = ''.join(chr(cp) for cp in scalars)
    rows.append(json.dumps({'property': name, 'input': text}, ensure_ascii=True,
                           separators=(',', ':')))
    counts[name] += 1
assert len(rows) == 500
assert set(counts) == properties
assert all(count == 100 for count in counts.values()), counts
data = ('\n'.join(rows) + '\n').encode()
destination.write_bytes(data)
metadata = {
    'quickcheck_version': '0.7.2',
    'quickcheck_commit': '10c1f3693b1abd0124c0c69a767b1726842e52ae',
    'unicode_segmentation_commit': '9e3f88c06ca275294ef4cb1daf0789f06a28611d',
    'generator': 'Original QuickCheck::quickcheck and StdThreadGen; OS entropy captured in fixture.',
    'defaults': {'tests': 100, 'max_tests': 10000, 'generator_size': 100, 'min_tests_passed': 0},
    'property_counts': dict(counts),
    'fixture_sha256': hashlib.sha256(data).hexdigest(),
    'captured_scalar_output_sha256': hashlib.sha256(capture.read_bytes()).hexdigest(),
    'generated_after_successful_original_property_run': True,
}
destination.with_name('quickcheck_manifest.json').write_text(json.dumps(metadata, indent=2) + '\n')
print(json.dumps(metadata, indent=2))
