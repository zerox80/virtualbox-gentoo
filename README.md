# virtualbox-gentoo

Ein Skript, das die Original-VirtualBox (Oracle) auf Gentoo mit **Secure Boot** einrichtet.

```bash
sudo bash virtualbox-einrichten.sh
```

## Was es macht

1. Schaltet `app-emulation/virtualbox` und `app-emulation/virtualbox-modules` frei (`~amd64`).
2. Setzt für die Kernelmodule `USE="modules-sign dist-kernel"`. Portage signiert `vboxdrv`,
   `vboxnetflt` und `vboxnetadp` dann mit deinem Schlüssel und baut sie bei jedem
   Kernel-Update neu.
3. Stellt KVM auf `enable_virt_at_load=0`, damit KVM VT-x nicht dauerhaft belegt.
4. Baut und installiert VirtualBox (`emerge`, dauert je nach Rechner 20–40 Minuten).
5. Nimmt dich in die Gruppe `vboxusers` auf.
6. Prüft, ob `vboxdrv` signiert ist und sich laden lässt.
7. Startet auf Nachfrage neu. Vorher fährt es VMs mit einem `vmctl` unter `~/VMs/*/` sauber
   herunter, falls es welche gibt.

## Voraussetzungen

- Gentoo amd64 mit Distribution-Kernel (`sys-kernel/gentoo-kernel` oder `-bin`)
- Ein Signierschlüssel für Kernelmodule, der als MOK eingetragen ist (`mokutil --list-enrolled`)
  und in `/etc/portage/make.conf` steht:

  ```bash
  MODULES_SIGN_KEY="/pfad/zum/schluessel.pem"
  MODULES_SIGN_CERT="/pfad/zum/zertifikat.pem"
  ```

Fehlt `MODULES_SIGN_KEY`, warnt das Skript. Mit Secure Boot lässt sich `vboxdrv` dann nicht laden.

## Hinweise

- **VirtualBox- und QEMU/KVM-VMs laufen nie gleichzeitig.** Beide brauchen VT-x für sich allein.
- `modinfo -F signer vboxdrv` ist bei PKCS#7-Signaturen leer. Das ist normal. Das Skript prüft
  stattdessen `sig_id` und ob sich das Modul laden lässt.
- Die Änderungen landen in `/etc/portage/package.accept_keywords/virtualbox`,
  `/etc/portage/package.use/virtualbox` und `/etc/modprobe.d/kvm-virtualbox.conf`.
