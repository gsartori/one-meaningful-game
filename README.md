# One Meaningful Game

### Turn Your R36H Into a Dedicated Single-Game Console

One Meaningful Game (OMG) is a custom setup for dArkOS that turns your R36H into a console focused on **one main game**.

The idea is simple: instead of constantly browsing a huge library, you choose one game to experience properly, while keeping a few side games available for occasional play.

<div align="center">

### This project is a gaming meditation.

[Download the original One Meaningful Game Collection Book](docs/OMG%20Collection/OMG%20Collection%20Book.pdf)

[Download the Console Operations Instruction Sheet](docs/OMG%20Console%20Operations.pdf)

[Join the discussion on Facebook](https://www.facebook.com/groups/one.meaningful.game)

![cover.png](cover.png)

</div>

## How it works

You create an **OMG collection** containing:

- one main game;
- optionally, two or three side games;
- optionally, a custom boot logo;
- optionally, a custom low-battery image.

The collection can contain games from different systems and cores. OMG and RetroArch settings are stored separately on the SD card's `BOOT/omg/config/` folder.

- **First boot:** your main game is launched.
- **Each subsequent reboot:** one of the optional side games is selected sequentially.

Only one collection can be installed at a time, but you can create as many collections as you like.

---

## Build your collection

1. Download the content of this project.

2. Rename:

   ```text
   EASYROMS/omg-collection/my-collection
   ```

   to your chosen collection name.

3. Put your main game inside:

   ```text
   roms/<core>/
   ```

   The folder name should match the RetroArch core library name **without** `_libretro.so`. Spaces in folder names are converted to underscores when looking up the core.

   For example:

   | ROM folder            | RetroArch core              |
   | --------------------- | --------------------------- |
   | `roms/fbneo/`         | `fbneo_libretro.so`         |
   | `roms/mame2003_plus/` | `mame2003_plus_libretro.so` |
   | `roms/snes9x/`        | `snes9x_libretro.so`        |
   | `roms/gambatte/`      | `gambatte_libretro.so`      |

   Any installed RetroArch core can be used without changing the scripts. See here for a list of available cores: https://buildbot.libretro.com/nightly/linux/x86_64/latest/

   The launcher supports `.zip` archives and common PlayStation disc formats: `.cue`, `.chd`, `.pbp`, `.iso`, `.m3u`, and `.ccd` (extension matching is case-insensitive). For a BIN/CUE game, keep the `.cue` and its referenced track files together; the launcher starts the `.cue` file. The selected core must support the format.

   > [!IMPORTANT]
   > Put BIOS files for all systems and cores under `roms/bios/` inside the collection. After installation, this is `/roms/omg/roms/bios/`, RetroArch's system directory. The launcher skips this folder when selecting games. Follow each core's documentation for required filenames and any core-specific subfolder.

   For compatibility with older collections, `mame2003` also selects `mame2003_plus_libretro.so`.


4. Edit:

   ```text
   BOOT/omg/config/omg.cfg
   ```

   and set:

   ```text
   install_collection=my-collection
   ```

   `omg.cfg` also contains these options:

   | Option | Description | Default |
   | --- | --- | --- |
   | `install_collection` | Name of the collection to install from `EASYROMS/omg-collection/<name>`. | — (required) |
   | `save_hiscore_on_power_off` | When `true`, asks RetroArch to save its files and close the current game before quitting during shutdown. | `true` |
   | `rom_selection_sort_ascending` | When `true`, selects ROMs in ascending alphabetical order; set it to `false` for descending order. | `true` |
   | `enable_cpu_max_performance` | When `true`, sets available CPU frequency governors to `performance` at startup. | `false` |
   | `enable_logging` | When `true`, writes OMG activity and error messages to `BOOT/omg/logs/omg.log`. | `false` |

   Boolean options use lowercase `true` or `false`.

   OMG reads `omg.cfg`, `retroarch.cfg`, and `retroarch-core-options.cfg` directly from `BOOT/omg/config/`. Edit these files on the BOOT partition; OMG does not copy them to EASYROMS.

5. **Optional:** add side games to:

   ```text
   roms/<core>/random/
   ```

   The core is determined by the folder containing `random`, so side games can use different cores from the main game.


6. **Optional:** add a collection cover for the boot screen.

   Use GIMP to convert and export any image in this format:

   * Windows Bitmap (`.bmp`)
   * 640×480 image
   * 24-bit RGB

   Save it as:

   ```text
   EASYROMS/omg-collection/my-collection/logo.bmp
   ```

7. **Optional:** add a custom low-battery image.

   Save it as:

   ```text
   EASYROMS/omg-collection/my-collection/low_battery.bmp
   ```

---

# Installation

OMG works with:

* [dArkOSRE-R36](https://github.com/southoz/dArkOSRE-R36)
* [dArkOSen-R36S](https://github.com/djparentx/dArkOSen-R36S)

The installation procedure is the same for both.

> [!IMPORTANT]
> **OMG's `BOOT` files must be copied to the SD card BEFORE the first dArkOS boot. If dArkOS has already been booted, reflash the SD card and start again.**
>
> The `EASYROMS/omg-collection/` folder is copied later during the installation.
>
> OMG changes dArkOS to run as a One Meaningful Game console. Once installation is complete, reverting to the standard dArkOS setup is not straightforward.

### 1. Flash dArkOS

Download the latest release of either:

* [dArkOSRE-R36](https://github.com/southoz/dArkOSRE-R36/releases)
* [dArkOSen-R36S](https://github.com/djparentx/dArkOSen-R36S/releases)

Flash it to your SD card following the instructions for your chosen firmware.

**Do not boot the console yet.**

### 2. Copy OMG to the BOOT partition

**Before the first boot**, copy the contents of OMG's:

```text
BOOT/
```

to the SD card's:

```text
BOOT/
```

partition.

Overwrite the existing:

```text
expandtoexfat.sh
```

file.

### 3. First boot

Insert the SD card and boot the console.

dArkOS and OMG will be installed automatically. The console may reboot several times.

Eventually you should see a message asking you to copy the OMG collection:

```text
============================================================

                     ONE MEANINGFUL GAME

    Copy the '/EASYROMS/omg-collection' to the EASYROMS partition

                             &

                     Reboot the system

============================================================
```

A blank or apparently frozen screen at this stage can also be normal.

### 4. Copy your collection

Switch off the console.

If necessary, hold the power button for approximately 10 seconds.

Remove the SD card and connect it to your PC.

Copy:

```text
EASYROMS/omg-collection/
```

to the SD card's:

```text
EASYROMS/
```

partition.

### 5. Finish the installation

Put the SD card back into the console and boot it again.

OMG will install the selected collection and reboot the console.

Your **One Meaningful Game** setup should now be ready.

---

## Have Fun :)

**Play less. Play meaningfully.**
