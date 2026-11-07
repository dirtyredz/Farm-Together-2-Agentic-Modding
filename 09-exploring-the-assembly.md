# Exploring the Game Assembly (IL2CPP)

How to find what to patch in Farm Together 2. Unlike Moonlight Peaks (Mono, readable IL), FT2 is IL2CPP:
`BepInEx\interop\*.dll` hold **signatures only**, no method bodies. Two tools cover it.

## 1. Interop signatures (fast, answers "what exists")

```powershell
# one-time, from any directory: copies BepInEx\interop + \core from build-host into <repo>\.tmp\game-ref
powershell -NoProfile -ExecutionPolicy Bypass -File tools\get-game-reference.ps1
```

`ilspycmd` (`dotnet tool install -g ilspycmd`; set `DOTNET_ROLL_FORWARD=Major` if only .NET 9/10 runtimes
are installed) lists types and prints member signatures (`ilspycmd -l c <dll>`, `ilspycmd -t <Type> <dll>`).
The bodies in that output are interop stubs; ignore them. Private/protected members show as `public`
in the wrapper. Nested lambdas show up as `<Method>b__N_M`, which tells you a closure is wired.

## 2. Cpp2IL ISIL dump (answers "what does it do")

Copy `GameAssembly.dll`, `FarmTogether2.exe`, `FarmTogether2_Data\globalgamemanagers` and
`FarmTogether2_Data\il2cpp_data\Metadata\global-metadata.dat` from build-host into a scratch folder (keep it out
of every repo; it is derived from the game), download the Cpp2IL Windows exe from
<https://github.com/SamboyCoding/Cpp2IL/releases> into its own folder, then:

```powershell
.\Cpp2IL.exe --game-path <scratch\game> --output-as isil --output-to <scratch\out>   # ~80 s
```

`<out>\IsilDump\<Assembly>\<Type>.txt` has, per method, raw x64 and an `ISIL:` listing in which many calls
are resolved by name (`Call EventSystem.SetSelectedGameObject`). Virtual calls appear as
`[vtable+offset]` only; derive the target from the slot order in the interop type. Search tips:

- Who calls X: `grep -rn "Call .*X" IsilDump` and print the enclosing `Method:` line with awk.
- Hover/selection: list every method calling `Selectable.Select` / `EventSystem.SetSelectedGameObject`.
- `UnityEngine.UI` is dumped too (`IsilDump\UnityEngine.UI\UnityEngine\...`), useful to confirm stock behaviour.
- Field offsets: `[reg+40]` is the 5th 8-byte slot after the 16-byte object header + base fields; compare with a
  stock method that you know (e.g. `Selectable.OnPointerDown` tests `navigation.mode` at `+40`).

## FT2 UI facts learned so far

- The game's input module is `UnityEngine.EventSystems.MilkInputModule` (in Assembly-CSharp). Its
  `HandlePointerExitAndEnterSelect` **selects every navigable Selectable the mouse enters** (hover = selection).
- Option lists derive from `ItemListBaseScreen` (shops, customization). Per tile: click -> `SubmitItem`
  (apply), selection (`UISelectionNotifier.OnSelection`) -> `SelectItem` (preview). Customization screens are
  `CustomizationBaseScreen` subclasses (Avatar, Farmhand, Pet, Vehicle, Fairy, Emote).
- `UIPointerHandler`, `UIButtonTween`, `UISelectedElementToCenter` react to pointer enter but only for
  visuals/bookkeeping (the last one suppresses auto-centering when the selection came from the mouse).
- Gamepad navigation: `UIGridGroupNavigation` -> `Selectable.Select()`; independent of the pointer path.
