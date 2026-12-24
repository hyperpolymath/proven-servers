-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the tftp server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module TFTPABI.Transitions

import TFTP.Transfer

%default total

||| The state changes that the server allows.
public export
data ValidTransferTransition : TransferState -> TransferState -> Type where
  ||| From Idle to Reading.
  IdleToReading : ValidTransferTransition Idle Reading
  ||| From Idle to Writing.
  IdleToWriting : ValidTransferTransition Idle Writing
  ||| From Reading to InError.
  ReadingToInError : ValidTransferTransition Reading InError
  ||| From Reading to Complete.
  ReadingToComplete : ValidTransferTransition Reading Complete
  ||| From Writing to InError.
  WritingToInError : ValidTransferTransition Writing InError
  ||| From Writing to Complete.
  WritingToComplete : ValidTransferTransition Writing Complete

||| A run of the server: one allowed change after another.
public export
data Run : TransferState -> TransferState -> Type where
  Done : Run s s
  (::) : ValidTransferTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : TransferState) -> Run Idle s
reached Idle = Done
reached Reading = IdleToReading :: Done
reached Writing = IdleToWriting :: Done
reached InError = IdleToReading :: ReadingToInError :: Done
reached Complete = IdleToReading :: ReadingToComplete :: Done

||| InError is final: no change leads out of it.
public export
inErrorIsFinal : ValidTransferTransition InError s -> Void
inErrorIsFinal IdleToReading impossible

||| Complete is final: no change leads out of it.
public export
completeIsFinal : ValidTransferTransition Complete s -> Void
completeIsFinal IdleToReading impossible
