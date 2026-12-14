#!/usr/bin/env bash
# Original-VirtualBox (Oracle) auf Gentoo einrichten, passend zu Secure Boot.
#
#   sudo bash virtualbox-einrichten.sh
#
# Voraussetzung: ein Signierschlüssel für Kernelmodule, der als MOK eingetragen ist und
# in /etc/portage/make.conf als MODULES_SIGN_KEY / MODULES_SIGN_CERT steht.
#
# Was das Skript macht:
#   1. VirtualBox + Kernelmodule freischalten (aktuelle ~amd64-Version)
#   2. Kernelmodule mit dem eingetragenen MOK-Schlüssel signieren lassen (modules-sign,
#      Schlüssel aus MODULES_SIGN_KEY in /etc/portage/make.conf) und bei jedem
#      Kernel-Update automatisch neu bauen (dist-kernel)
#   3. KVM so einstellen, dass es VT-x nur belegt, solange eine QEMU-VM läuft
#   4. VirtualBox bauen und installieren (emerge)
#   5. dich zur Gruppe vboxusers hinzufügen
#   6. prüfen, ob das Modul signiert ist und geladen werden kann
#   7. auf Wunsch: VMs mit vmctl unter ~/VMs sauber herunterfahren und neu starten
#
# Danach gilt: VirtualBox-VMs und QEMU-VMs laufen nie gleichzeitig.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Bitte mit sudo starten:  sudo bash $0" >&2
  exit 1
fi
USER_NAME="${SUDO_USER:-}"
if [[ -z "$USER_NAME" || "$USER_NAME" == root ]]; then
  echo "Bitte als normaler Benutzer mit sudo starten, nicht aus einer root-Shell." >&2
  exit 1
fi
USER_HOME=$(getent passwd "$USER_NAME" | cut -d: -f6)

# [e] verhindert, dass pgrep eine Shell findet, deren Kommandozeile dieses Muster enthält
if pgrep -f 'python-exec/.*/emerg[e]' >/dev/null; then
  echo "Es läuft schon ein emerge (vermutlich wartet ein anderer Terminal-Tab auf Yes/No)." >&2
  echo "Dort mit No antworten oder Strg+C drücken, dann dieses Skript erneut starten." >&2
  exit 1
fi

echo "== 1/6 Paket-Einstellungen"
printf '%s\n' 'app-emulation/virtualbox ~amd64' 'app-emulation/virtualbox-modules ~amd64' \
  > /etc/portage/package.accept_keywords/virtualbox
echo 'app-emulation/virtualbox-modules modules-sign dist-kernel' > /etc/portage/package.use/virtualbox
grep -q '^MODULES_SIGN_KEY=' /etc/portage/make.conf \
  || echo "WARNUNG: MODULES_SIGN_KEY fehlt in /etc/portage/make.conf, das Modul wird nicht signiert." >&2

echo "== 2/6 KVM: VT-x nur belegen, solange eine QEMU-VM läuft"
echo 'options kvm enable_virt_at_load=0' > /etc/modprobe.d/kvm-virtualbox.conf

echo "== 3/6 VirtualBox bauen und installieren (dauert eine Weile)"
emerge --verbose --update --newuse app-emulation/virtualbox app-emulation/virtualbox-modules

echo "== 4/6 $USER_NAME zur Gruppe vboxusers hinzufügen"
gpasswd -a "$USER_NAME" vboxusers

echo "== 5/6 Kernelmodul prüfen"
# Neuere PKCS#7-Signaturen zeigen keinen Signierer in modinfo, daher die Signatur-Kennung prüfen
sig=$(modinfo -F sig_id vboxdrv 2>/dev/null || true)
if [[ -n "$sig" ]]; then
  echo "vboxdrv ist signiert ($sig)."
else
  echo "WARNUNG: vboxdrv ist nicht signiert. Mit Secure Boot wird es nicht geladen." >&2
fi
if modprobe vboxdrv; then
  echo "vboxdrv lässt sich laden (Secure Boot akzeptiert die Signatur)."
else
  echo "FEHLER: vboxdrv lässt sich nicht laden, Ausgabe von dmesg:" >&2
  dmesg | tail -n 5 >&2
  exit 1
fi

echo "== 6/6 Neustart"
echo "Für die KVM-Einstellung und die Gruppe vboxusers ist ein Neustart nötig."
echo "Vorher werden alle VMs mit einem vmctl in $USER_HOME/VMs/*/ sauber heruntergefahren"
echo "(falls vorhanden). Andere laufende VMs bitte vorher selbst beenden."
read -r -p "Jetzt herunterfahren und neu starten? [j/N] " antwort || antwort=""
if [[ "$antwort" == [jJ]* ]]; then
  for d in "$USER_HOME"/VMs/*/; do
    [[ -x "$d/vmctl" ]] || continue
    echo "-- $(basename "$d")"
    sudo -u "$USER_NAME" -H "$d/vmctl" stop || echo "WARNUNG: $(basename "$d") ließ sich nicht sauber stoppen." >&2
  done
  systemctl reboot
else
  echo "Später selbst neu starten. Vorher laufende QEMU/KVM-VMs beenden."
fi
