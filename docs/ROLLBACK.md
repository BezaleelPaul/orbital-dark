# Rollback

Every component can be removed on its own. All backups live in
`backups/` inside this project, timestamped at the moment of install.

## Plasma splash (user level)

Fast path:

```sh
scripts/uninstall.sh --plasma
```

This removes `~/.local/share/plasma/look-and-feel/org.orbital.dark` and restores
`~/.config/ksplashrc` from the most recent backup.

Manual equivalent:

```sh
# list backups, newest last
ls -1 backups/ksplashrc-*

# restore
cp backups/ksplashrc-<timestamp> ~/.config/ksplashrc

# remove the package
rm -rf ~/.local/share/plasma/look-and-feel/org.orbital.dark
```

If you also want the previous package back:

```sh
rm -rf ~/.local/share/plasma/look-and-feel/org.orbital.dark
cp -a backups/lnf-org.orbital.dark-<timestamp> \
      ~/.local/share/plasma/look-and-feel/org.orbital.dark
```

Your desktop look and feel was never modified, so nothing else needs undoing.

## SDDM greeter (system level)

```sh
scripts/uninstall.sh --sddm
```

This deletes `/etc/sddm.conf.d/zz-orbital-dark.conf` and the theme directory.
Removing the `zz-` file restores the previous theme automatically, because
`kde_settings.conf` and `lubuntu_settings.conf` still say `Current=lubuntu`.

Manual equivalent:

```sh
sudo rm -f /etc/sddm.conf.d/zz-orbital-dark.conf
sudo rm -rf /usr/share/sddm/themes/org.orbital.dark
```

The change takes effect at the next greeter start (logout, or `sudo systemctl
restart sddm` — which will end the current session).

### If the greeter will not load

Symptoms: black screen with a text login prompt, or a spinner that never
accepts input.

1. Switch to a TTY: `Ctrl+Alt+F3`.
2. Log in.
3. Remove the override:

   ```sh
   sudo rm -f /etc/sddm.conf.d/zz-orbital-dark.conf
   sudo systemctl restart sddm
   ```

If that is not enough, force the known-good theme explicitly:

```sh
printf '[Theme]\nCurrent=lubuntu\n' | sudo tee /etc/sddm.conf.d/zz-orbital-dark.conf
sudo systemctl restart sddm
```

Then delete the file again once you are back in.

## Plymouth boot splash (system level)

```sh
scripts/uninstall.sh --plymouth
```

This restores the recorded previous alternative and rebuilds the initramfs.

Manual equivalent:

```sh
# what was selected before install
cat backups/plymouth-previous.txt

# restore that value
sudo update-alternatives --set default.plymouth \
    /usr/share/plymouth/themes/ubuntustudio-logo/ubuntustudio-logo.plymouth

# rebuild so the initramfs stops shipping the theme
sudo update-initramfs -u -k all

# optionally remove the theme
sudo rm -rf /usr/share/plymouth/themes/org.orbital.dark
```

You can also let `update-alternatives` pick the best candidate again:

```sh
sudo update-alternatives --auto default.plymouth
```

### If the machine hangs at boot

A broken Plymouth does **not** stop the boot. Plymouth is cosmetic; if the
theme fails, `plymouthd` logs an error and the kernel continues, usually
dropping to a text splash or a black screen that still reaches the display
manager. Give it 30 seconds before assuming a hang.

If nothing appears:

1. Wait for the display manager. It will usually still come up.
2. If it does not, switch to a TTY (`Ctrl+Alt+F3`) and log in blind — the
   system is running, only the splash is misbehaving.
3. Restore:

   ```sh
   sudo update-alternatives --auto default.plymouth
   sudo update-initramfs -u -k all
   sudo reboot
   ```

4. If you cannot get a TTY, boot an older kernel from the GRUB menu (hold
   `Shift` during boot if the menu is hidden) — its initramfs predates the
   change. Then run the two commands above.

To disable the graphical splash entirely while keeping a normal boot:

```sh
sudo update-alternatives --set default.plymouth \
    /usr/share/plymouth/themes/text.plymouth
sudo update-initramfs -u -k all
```

## Remove everything

```sh
scripts/uninstall.sh --all
```

Restores the Plasma package backup if one exists, removes the SDDM override,
and restores the previous Plymouth alternative. It does not delete `backups/`;
that is yours to prune.
