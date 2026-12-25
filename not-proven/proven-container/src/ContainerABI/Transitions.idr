-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the container server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module ContainerABI.Transitions

import Container.Types

%default total

||| The state changes that the server allows.
public export
data ValidContainerTransition : ContainerState -> ContainerState -> Type where
  ||| From Creating to Stopped: after create op.
  CreatingToStopped : ValidContainerTransition Creating Stopped
  ||| Stays in Running: exec, self-loop.
  StayRunning : ValidContainerTransition Running Running
  ||| From Running to Paused: pause.
  RunningToPaused : ValidContainerTransition Running Paused
  ||| From Running to Restarting: restart.
  RunningToRestarting : ValidContainerTransition Running Restarting
  ||| From Running to Stopped: stop/kill.
  RunningToStopped : ValidContainerTransition Running Stopped
  ||| From Paused to Running: unpause.
  PausedToRunning : ValidContainerTransition Paused Running
  ||| From Paused to Restarting: restart.
  PausedToRestarting : ValidContainerTransition Paused Restarting
  ||| From Paused to Stopped: stop/kill.
  PausedToStopped : ValidContainerTransition Paused Stopped
  ||| From Restarting to Running: after restart.
  RestartingToRunning : ValidContainerTransition Restarting Running
  ||| From Restarting to Stopped: stop/kill.
  RestartingToStopped : ValidContainerTransition Restarting Stopped
  ||| From Stopped to Running: start.
  StoppedToRunning : ValidContainerTransition Stopped Running
  ||| From Stopped to Restarting: restart.
  StoppedToRestarting : ValidContainerTransition Stopped Restarting
  ||| From Stopped to Removing: remove.
  StoppedToRemoving : ValidContainerTransition Stopped Removing
  ||| From Dead to Running: start.
  DeadToRunning : ValidContainerTransition Dead Running
  ||| From Dead to Removing: remove.
  DeadToRemoving : ValidContainerTransition Dead Removing

||| A run of the server: one allowed change after another.
public export
data Run : ContainerState -> ContainerState -> Type where
  Done : Run s s
  (::) : ValidContainerTransition a b -> Run b c -> Run a c

||| The states that can be reached from Creating.
public export
data Known : ContainerState -> Type where
  KnownCreating : Known Creating
  KnownRunning : Known Running
  KnownPaused : Known Paused
  KnownRestarting : Known Restarting
  KnownStopped : Known Stopped
  KnownRemoving : Known Removing

||| Each of them can indeed be reached.
public export
reached : Known s -> Run Creating s
reached KnownCreating = Done
reached KnownRunning = CreatingToStopped :: StoppedToRunning :: Done
reached KnownPaused = CreatingToStopped :: StoppedToRunning :: RunningToPaused :: Done
reached KnownRestarting = CreatingToStopped :: StoppedToRestarting :: Done
reached KnownStopped = CreatingToStopped :: Done
reached KnownRemoving = CreatingToStopped :: StoppedToRemoving :: Done

||| A change leads to one of them.
public export
knownStep : ValidContainerTransition a b -> Known b
knownStep CreatingToStopped = KnownStopped
knownStep StayRunning = KnownRunning
knownStep RunningToPaused = KnownPaused
knownStep RunningToRestarting = KnownRestarting
knownStep RunningToStopped = KnownStopped
knownStep PausedToRunning = KnownRunning
knownStep PausedToRestarting = KnownRestarting
knownStep PausedToStopped = KnownStopped
knownStep RestartingToRunning = KnownRunning
knownStep RestartingToStopped = KnownStopped
knownStep StoppedToRunning = KnownRunning
knownStep StoppedToRestarting = KnownRestarting
knownStep StoppedToRemoving = KnownRemoving
knownStep DeadToRunning = KnownRunning
knownStep DeadToRemoving = KnownRemoving

||| So a run from Creating never leaves them.
public export
staysKnown : Known a -> Run a c -> Known c
staysKnown known Done = known
staysKnown _ (s :: rest) = staysKnown (knownStep s) rest

||| No run from Creating ever gets to Dead: the table has no way in.
public export
deadNeverReached : Run Creating Dead -> Void
deadNeverReached run = case staysKnown KnownCreating run of _ impossible

||| Removing is final: no change leads out of it.
public export
removingIsFinal : ValidContainerTransition Removing s -> Void
removingIsFinal CreatingToStopped impossible
