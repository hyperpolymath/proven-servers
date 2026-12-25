-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the wasm server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module WASMABI.Transitions

%default total

||| Where the server is in its work.
public export
data ModuleState : Type where
  Unloaded : ModuleState
  Loaded : ModuleState
  Instantiated : ModuleState
  Running : ModuleState
  Trapped : ModuleState

||| The number that stands for a ModuleState across the C interface.
public export
moduleStateToTag : ModuleState -> Bits8
moduleStateToTag Unloaded = 0
moduleStateToTag Loaded = 1
moduleStateToTag Instantiated = 2
moduleStateToTag Running = 3
moduleStateToTag Trapped = 4

||| Read the number back; an unknown one gives Nothing.
public export
tagToModuleState : Bits8 -> Maybe ModuleState
tagToModuleState 0 = Just Unloaded
tagToModuleState 1 = Just Loaded
tagToModuleState 2 = Just Instantiated
tagToModuleState 3 = Just Running
tagToModuleState 4 = Just Trapped
tagToModuleState _ = Nothing

||| Reading back an encoded ModuleState gives the one you started with.
public export
moduleStateRoundtrip : (x : ModuleState) -> tagToModuleState (moduleStateToTag x) = Just x
moduleStateRoundtrip Unloaded = Refl
moduleStateRoundtrip Loaded = Refl
moduleStateRoundtrip Instantiated = Refl
moduleStateRoundtrip Running = Refl
moduleStateRoundtrip Trapped = Refl

||| The state changes that the server allows.
public export
data ValidModuleTransition : ModuleState -> ModuleState -> Type where
  ||| From Unloaded to Loaded.
  UnloadedToLoaded : ValidModuleTransition Unloaded Loaded
  ||| From Loaded to Instantiated.
  LoadedToInstantiated : ValidModuleTransition Loaded Instantiated
  ||| From Instantiated to Running.
  InstantiatedToRunning : ValidModuleTransition Instantiated Running
  ||| From Running to Instantiated: re-instantiate.
  RunningToInstantiated : ValidModuleTransition Running Instantiated
  ||| From Running to Trapped.
  RunningToTrapped : ValidModuleTransition Running Trapped
  ||| From Trapped to Unloaded: cleanup.
  TrappedToUnloaded : ValidModuleTransition Trapped Unloaded

||| A run of the server: one allowed change after another.
public export
data Run : ModuleState -> ModuleState -> Type where
  Done : Run s s
  (::) : ValidModuleTransition a b -> Run b c -> Run a c

||| Every state can be reached from Unloaded.
public export
reached : (s : ModuleState) -> Run Unloaded s
reached Unloaded = Done
reached Loaded = UnloadedToLoaded :: Done
reached Instantiated = UnloadedToLoaded :: LoadedToInstantiated :: Done
reached Running = UnloadedToLoaded :: LoadedToInstantiated :: InstantiatedToRunning :: Done
reached Trapped = UnloadedToLoaded :: LoadedToInstantiated :: InstantiatedToRunning :: RunningToTrapped :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ModuleState) -> (t : ModuleState ** ValidModuleTransition s t)
neverStuck Unloaded = (_ ** UnloadedToLoaded)
neverStuck Loaded = (_ ** LoadedToInstantiated)
neverStuck Instantiated = (_ ** InstantiatedToRunning)
neverStuck Running = (_ ** RunningToInstantiated)
neverStuck Trapped = (_ ** TrappedToUnloaded)
