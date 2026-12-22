"""Test the working tree as a dependency without publishing it."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent
with tempfile.TemporaryDirectory() as tmp:
    app = Path(tmp) / "app"
    app.mkdir()
    (app / "moon.mod").write_text('name = "verify/consumer"\nimport { "cauchyQ/moonbit-roaring@0.3.1", }\n')
    subprocess.run(["moon", "work", "init", str(root), "app"], cwd=tmp, check=True)
    (app / "moon.pkg").write_text('import { "cauchyQ/moonbit-roaring" @rb, }\npkgtype(kind: "executable")\n')
    (app / "main.mbt").write_text("""fn main {
  let x = @rb.UInt32Bitmap::new().add(4294967295U).add(2147483648U)
  let y = @rb.decode_portable_uint32(x.serialize_portable_compact()).unwrap()
  if y.cardinality() != 2UL || !y.contains(4294967295U) || !y.contains(2147483648U) {
    abort("high bits lost")
  }
  println("consumer OK")
}
""")
    for target in ("wasm", "wasm-gc", "js", "native"):
        print(target, flush=True)
        subprocess.run(["moon", "run", ".", "--target", target], cwd=app, check=True)
