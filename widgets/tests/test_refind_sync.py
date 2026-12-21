import importlib.util
import json
import struct
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
cargador = SourceFileLoader("refind_sync", str(REPO / "configs/system/refind-sync"))
modulo = importlib.util.module_from_spec(importlib.util.spec_from_loader("refind_sync", cargador))
cargador.exec_module(modulo)
TEMA = json.loads((REPO / "configs/refind/tema.json").read_text())
LIMINE = """timeout: 15
/+CachyOS
  //linux-cachyos
  comment: kernel-id=linux-cachyos
  module_path: boot():/id/linux-cachyos/initramfs#aa
  path: boot():/id/linux-cachyos/vmlinuz#bb
  cmdline: quiet splash rw root=UUID=1
  //linux-cachyos-lts
  comment: kernel-id=linux-cachyos-lts
  module_path: boot():/id/linux-cachyos-lts/initramfs#cc
  path: boot():/id/linux-cachyos-lts/vmlinuz#dd
  cmdline: quiet splash rw root=UUID=1
     //Snapshots
     ////linux-cachyos
     comment: kernel-id=linux-cachyos
     module_path: boot():/id/limine_history/initramfs_viejo#ee
     path: boot():/id/limine_history/vmlinuz_viejo#ff
     cmdline: quiet rw rootflags=subvol=/@/.snapshots/1/snapshot
"""


class Configuracion(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.esp = Path(tmp.name)
        (self.esp / "limine.conf").write_text(LIMINE)

    def test_usa_el_kernel_actual_y_no_el_de_las_instantaneas(self):
        conf, _ = modulo.configuracion(self.esp, TEMA, {})
        self.assertIn("loader /id/linux-cachyos/vmlinuz\n", conf)
        self.assertNotIn("limine_history", conf)
        self.assertNotIn("#", conf.split("\n", 1)[1])

    def test_eac_y_windows_van_por_el_firmware(self):
        conf, _ = modulo.configuracion(self.esp, TEMA, {"eac": "0005", "windows": "0004"})
        self.assertIn("firmware_bootnum 0005", conf)
        self.assertIn("firmware_bootnum 0004", conf)
        self.assertNotIn("linux-cachyos-eac", conf)
        self.assertNotIn("bootmgfw", conf)

    def test_rendimiento_es_el_kernel_normal_con_la_marca_de_la_nvidia(self):
        conf, _ = modulo.configuracion(self.esp, TEMA, {})
        bloque = conf.split('menuentry "Rendimiento" {', 1)[1].split("\n}", 1)[0]
        self.assertIn("loader /id/linux-cachyos/vmlinuz", bloque)
        self.assertIn('options "quiet splash rw root=UUID=1 linuxricing.gpu=nvidia"', bloque)
        self.assertNotIn("linuxricing.gpu", conf.split('menuentry "Rendimiento"', 1)[0])

    def test_incluye_proxima_conf_para_arranque_puntual(self):
        conf, _ = modulo.configuracion(self.esp, TEMA, {})
        self.assertIn("include proxima.conf", conf)
        modulo.escribir_proxima(self.esp, "rendimiento")
        contenido = (self.esp / "EFI/refind/proxima.conf").read_text()
        self.assertIn('default_selection "Rendimiento"', contenido)
        modulo.escribir_proxima(self.esp, "limpiar")
        self.assertNotIn("default_selection", (self.esp / "EFI/refind/proxima.conf").read_text())

    def test_todos_los_mundos_caben_a_la_vez_en_refind(self):
        ancho = TEMA["pantalla"][0]
        t0 = TEMA["iconos"]["grande"] * 9 // 8
        visibles = ancho // (t0 + 8) - 1
        self.assertGreaterEqual(visibles, len(TEMA["mundos"]))

    def test_sin_entrada_uefi_no_hay_mundo(self):
        conf, _ = modulo.configuracion(self.esp, TEMA, {})
        self.assertNotIn('menuentry "Windows"', conf)
        self.assertNotIn('menuentry "Rescate"', conf)

    def test_el_tema_tiene_todas_las_imagenes(self):
        tema = REPO / "configs/refind/tema"
        nombres = ["fondo", "fuente", "seleccion_grande", "seleccion_pequena", "vol_efi"]
        nombres += [f"mundo_{m['id']}" for m in TEMA["mundos"]] + [h["fichero"] for h in TEMA["herramientas"]]
        self.assertEqual(sorted(nombres), sorted(p.stem for p in tema.glob("*.png")))

    def test_los_iconos_miden_lo_que_dibuja_refind_sin_escalar(self):
        def medida(nombre):
            return struct.unpack(">II", (REPO / f"configs/refind/tema/{nombre}.png").read_bytes()[16:24])

        grande, pequeno = TEMA["iconos"]["grande"], TEMA["iconos"]["pequeno"]
        esperadas = {"fondo": tuple(TEMA["pantalla"]), "seleccion_grande": (grande * 9 // 8,) * 2,
                     "seleccion_pequena": (pequeno * 4 // 3,) * 2}
        esperadas |= {f"mundo_{m['id']}": (grande, grande) for m in TEMA["mundos"]}
        esperadas |= {h["fichero"]: (pequeno, pequeno) for h in TEMA["herramientas"]}
        self.assertEqual(esperadas, {n: medida(n) for n in esperadas})


if __name__ == "__main__":
    unittest.main()
