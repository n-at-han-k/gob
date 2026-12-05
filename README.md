<img src="./res/gobby-the-vole.jpg" alt="Gobby the vole" style="width: 100%;">

## Etymology: *gobber*

**gobber** /ˈɡɒb.ə/ *noun* — regional slang (Northern England, Yorkshire & the North Midlands; also Irish English)

1. a mouthy one; a talker, a loudmouth — from *gob*, "mouth"
2. a familiar form of address between mates: *ey up, gobbah!*

> "Ey up gobbah! What's cookin'?"
> "Nowt, mate — just clanging pans."

*(Translation for southerners: "Hello, mouthy. What's happening?" / "Nothing, mate — just making a racket.")*

*gobber* is *gob* + *-er*, literally "one who gobs". *Gob* has meant "mouth" in Scottish, northern English and Irish English since the 16th century, probably from Irish and Scottish Gaelic *gob*, "beak, bill" — a bird's mouth. *Gobber* is someone who is all mouth, and by the usual alchemy of northern banter the insult wears down into a term of endearment, the way *bugger* and *daft ha'porth* do. *Ey up* and *nowt* ("nothing") belong to the same dialect layer.

For this project the pun is deliberate: a **gobber** is one who *gobs* — takes Ruby and emits Go. The mascot, [Gobby the vole](./res/gobby-the-vole.jpg), is named from the same root: *gobby*, "mouthy, opinionated".

<hr>

```
$ gem install gob-lang
$ gob help


                             ;=_|)_
      gob                   ,   o  '-/_
                 ________ ;'  <      Y/
              _-'        '        _.'=
             /                   /
  _=--     _/             _  | ;
  -=______/ _         _===   /
        --"-' '--==== --"-   ""-

Commands:
  gob build FILE                # Transpile and build a Gob program
  gob completion --shell=SHELL  # Generate shell completion script
  gob fmt [PATH...]             # Format Gob source in place
  gob help [COMMAND]            # Describe available commands or one specific...
  gob run FILE [ARGS...]        # Transpile and run a Gob program
  gob transpile [PATH...]       # Transpile Gob source to Go
  gob tree                      # Print a tree of all available commands
  gob version                   # Print Gob version
  gob vet [PATH...]             # Validate Gob source
```

<hr>

## Install

### Ruby gem

```sh
gem install gob-lang
```

### Debian/Ubuntu

To install:

```sh
(type -p wget >/dev/null || (sudo apt update && sudo apt install wget -y)) \
	&& sudo mkdir -p -m 755 /etc/apt/keyrings \
	&& out=$(mktemp) && wget -nv -O$out https://n-at-han-k.github.io/gob/public.gpg \
	&& cat $out | sudo gpg --dearmor -o /etc/apt/keyrings/gob.gpg > /dev/null \
	&& sudo chmod go+r /etc/apt/keyrings/gob.gpg \
	&& sudo mkdir -p -m 755 /etc/apt/sources.list.d \
	&& echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/gob.gpg] https://n-at-han-k.github.io/gob/apt stable main" | sudo tee /etc/apt/sources.list.d/gob.list > /dev/null \
	&& sudo apt update \
	&& sudo apt install gob -y
```

To upgrade:

```sh
sudo apt update
sudo apt install gob
```

### Fedora/RHEL

To install:

```sh
sudo curl -fsSL https://n-at-han-k.github.io/gob/rpm/gob.repo -o /etc/yum.repos.d/gob.repo \
	&& sudo dnf install -y gob
```

To upgrade:

```sh
sudo dnf upgrade gob
```

### Nix

```sh
nix profile install github:n-at-han-k/gob
```

### openSUSE/SUSE

To install:

```sh
sudo zypper addrepo https://n-at-han-k.github.io/gob/rpm/gob.repo \
	&& sudo zypper --gpg-auto-import-keys refresh \
	&& sudo zypper install -y gob
```

To upgrade:

```sh
sudo zypper refresh
sudo zypper update gob
```

### Homebrew (Linux)

```sh
brew install n-at-han-k/tap/gob
```

### Arch Linux

To install, add the repo key and repo to `/etc/pacman.conf`:

```sh
curl -fsSL https://n-at-han-k.github.io/gob/public.gpg | sudo pacman-key --add -
sudo pacman-key --lsign-key 3961C3FFF06B3F67
printf '\n[gob]\nSigLevel = Required DatabaseOptional\nServer = https://n-at-han-k.github.io/gob/arch/$arch\n' | sudo tee -a /etc/pacman.conf
sudo pacman -Sy gob
```

To upgrade:

```sh
sudo pacman -Sy gob
```

## Download

Prebuilt binaries from the [latest release](https://github.com/n-at-han-k/gob/releases/latest):

- [gob_linux_amd64](https://github.com/n-at-han-k/gob/releases/latest/download/gob_linux_amd64)
- [gob_linux_arm64](https://github.com/n-at-han-k/gob/releases/latest/download/gob_linux_arm64)

Debian/Ubuntu packages:

- [gob_amd64.deb](https://github.com/n-at-han-k/gob/releases/latest/download/gob_amd64.deb)
- [gob_arm64.deb](https://github.com/n-at-han-k/gob/releases/latest/download/gob_arm64.deb)

Fedora/RHEL packages:

- [gob_x86_64.rpm](https://github.com/n-at-han-k/gob/releases/latest/download/gob_x86_64.rpm)
- [gob_aarch64.rpm](https://github.com/n-at-han-k/gob/releases/latest/download/gob_aarch64.rpm)

## Projects using this

- [cloudfs](https://github.com/n-at-han-k/cloudfs) - virtual filesystem for cloud storage

## Special thanks

- [syntax_tree](https://github.com/ruby-syntax-tree/syntax_tree) - the Ruby parser Gob is built on

<hr>

RIP T. A. Davis
