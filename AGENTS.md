# Roblox Rojo Workflow

## Project structure

- Treat the Rojo project and its source files as the source of truth for code. Follow the existing directory layout and naming conventions.
- Keep all models outside Rojo in the authored place. Keep templates and visual assets in `ReplicatedStorage.Assets`; do not store model files under `src` or add Rojo mappings for them.
- Keep scripts focused. Put reusable behavior, data, and distinct features in small `ModuleScript`s; use entry-point scripts mainly to connect and initialize them. Avoid one large script that owns unrelated systems.
- Keep dependencies explicit. Prefer requiring a module over duplicating its logic in another script.

## Variables and initialization

- Declare services, module imports, constants, configuration, and state variables near the top of each script when possible.
- Keep `init` or `start` functions focused on setup, connections, and work that requires the game to be running. Avoid introducing most variables inside those functions when they can be declared clearly at the top.
- Keep temporary values local to the function that uses them. Only store shared state at module scope when it needs to survive between calls.

## Networking with Blink

- Use Blink for remote events and other client-server messages. Define or change the network schema in `network.blink` instead of creating ad hoc Roblox remotes.
- After changing `network.blink`, run `blink network` to regenerate Blink's network code. Do not manually edit generated files.
- Update both the sender and receiver to use the generated Blink API, and keep network handling in focused modules.

## Roblox Studio MCP

- You may use the Studio MCP to inspect the DataModel, find exact object paths, read property values, and create or configure objects needed for the task with the MCP.
- Do not use the Studio MCP to run, playtest, or test the game. Do not claim that Studio behavior was verified through playtesting.
- Keep Rojo-managed code in source files so it can be reviewed and synced reliably. If you create an object in Studio, make sure its path and configuration fit the Rojo project structure.

## Before finishing

- Check that changed scripts are in the correct Rojo-mapped location and that requires and object paths match the project.
- If the Blink schema changed, confirm `blink network` completed and the generated files are up to date.
- Report what changed and any behavior that still needs an in-Studio playtest by the developer.
