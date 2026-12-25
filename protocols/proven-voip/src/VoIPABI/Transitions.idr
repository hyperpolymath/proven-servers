-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the voip server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module VoIPABI.Transitions

import VoIP.Types

%default total

||| The state changes that the server allows.
public export
data ValidDialogTransition : DialogState -> DialogState -> Type where
  ||| From Early to Confirmed.
  EarlyToConfirmed : ValidDialogTransition Early Confirmed
  ||| From Early to Terminated.
  EarlyToTerminated : ValidDialogTransition Early Terminated
  ||| From Confirmed to Terminated.
  ConfirmedToTerminated : ValidDialogTransition Confirmed Terminated

||| A run of the server: one allowed change after another.
public export
data Run : DialogState -> DialogState -> Type where
  Done : Run s s
  (::) : ValidDialogTransition a b -> Run b c -> Run a c

||| Every state can be reached from Early.
public export
reached : (s : DialogState) -> Run Early s
reached Early = Done
reached Confirmed = EarlyToConfirmed :: Done
reached Terminated = EarlyToTerminated :: Done

||| Terminated is final: no change leads out of it.
public export
terminatedIsFinal : ValidDialogTransition Terminated s -> Void
terminatedIsFinal EarlyToConfirmed impossible
