# .\bedrock-package-dependecy-test\

test dependecy for bedrock-package

## Dependencies

Make sure these are installed before using the project:

- [Node.js](https://nodejs.org/en)
- [copper.rs](https://github.com/Paperweightt/oxidized_copper)
- [mct](https://github.com/Mojang/minecraft-creator-tools)
- Minecraft Bedrock Edition

## Setup

Install project dependencies and link packs:

```powershell
npm i
just link
```

## Available Commands

### Build

Builds the addon using esbuild:

```powershell
just build
```

### Watch Mode

Automatically rebuilds on file changes:

```powershell
just build-watch
```

### Link Addon to Minecraft

Creates and remove development links for the behavior and resource packs:

```powershell
just link
just unlink
```

### Bump Manifest Version

Updates the manifest version for both packs:

```powershell
just bump fix
just bump minor
just bump major
```

### Create Mcaddon

Compile mcaddon in dist directory:

```powershell
just mcaddon
```

### Create world

Create mcworld in common mojang world directory:

```powershell
just mcworld
```

## Notes

- The project is configured for Windows.
- Paths target the Minecraft Bedrock development pack directories inside `%USERPROFILE%/AppData/Roaming`.
- The build pipeline uses `tsdown.config.mjs`.
