-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the media server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module MediaABI.Transitions

import MediaABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidPlayerTransition : PlayerState -> PlayerState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidPlayerTransition PSIdle PSReady
  ||| From Ready to Playing.
  ReadyToPlaying : ValidPlayerTransition PSReady PSPlaying
  ||| From Ready to Stopping.
  ReadyToStopping : ValidPlayerTransition PSReady PSStopping
  ||| From Playing to Paused.
  PlayingToPaused : ValidPlayerTransition PSPlaying PSPaused
  ||| From Playing to Stopping.
  PlayingToStopping : ValidPlayerTransition PSPlaying PSStopping
  ||| From Paused to Playing.
  PausedToPlaying : ValidPlayerTransition PSPaused PSPlaying
  ||| From Paused to Stopping.
  PausedToStopping : ValidPlayerTransition PSPaused PSStopping
  ||| From Stopping to Idle.
  StoppingToIdle : ValidPlayerTransition PSStopping PSIdle

||| A run of the server: one allowed change after another.
public export
data Run : PlayerState -> PlayerState -> Type where
  Done : Run s s
  (::) : ValidPlayerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : PlayerState) -> Run PSIdle s
reached PSIdle = Done
reached PSReady = IdleToReady :: Done
reached PSPlaying = IdleToReady :: ReadyToPlaying :: Done
reached PSPaused = IdleToReady :: ReadyToPlaying :: PlayingToPaused :: Done
reached PSStopping = IdleToReady :: ReadyToStopping :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : PlayerState) -> (t : PlayerState ** ValidPlayerTransition s t)
neverStuck PSIdle = (_ ** IdleToReady)
neverStuck PSReady = (_ ** ReadyToPlaying)
neverStuck PSPlaying = (_ ** PlayingToPaused)
neverStuck PSPaused = (_ ** PausedToPlaying)
neverStuck PSStopping = (_ ** StoppingToIdle)
