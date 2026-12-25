-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the rtsp server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module RTSPABI.Transitions

import RTSP.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| From Init to Ready: SETUP.
  InitToReady : ValidSessionTransition Init Ready
  ||| From Ready to Init: TEARDOWN.
  ReadyToInit : ValidSessionTransition Ready Init
  ||| From Ready to Playing: PLAY.
  ReadyToPlaying : ValidSessionTransition Ready Playing
  ||| From Ready to Recording: RECORD.
  ReadyToRecording : ValidSessionTransition Ready Recording
  ||| From Playing to Init: TEARDOWN.
  PlayingToInit : ValidSessionTransition Playing Init
  ||| From Playing to Ready: PAUSE.
  PlayingToReady : ValidSessionTransition Playing Ready
  ||| From Recording to Init: TEARDOWN.
  RecordingToInit : ValidSessionTransition Recording Init
  ||| From Recording to Ready: PAUSE.
  RecordingToReady : ValidSessionTransition Recording Ready

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| Every state can be reached from Init.
public export
reached : (s : SessionState) -> Run Init s
reached Init = Done
reached Ready = InitToReady :: Done
reached Playing = InitToReady :: ReadyToPlaying :: Done
reached Recording = InitToReady :: ReadyToRecording :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : SessionState) -> (t : SessionState ** ValidSessionTransition s t)
neverStuck Init = (_ ** InitToReady)
neverStuck Ready = (_ ** ReadyToInit)
neverStuck Playing = (_ ** PlayingToInit)
neverStuck Recording = (_ ** RecordingToInit)
