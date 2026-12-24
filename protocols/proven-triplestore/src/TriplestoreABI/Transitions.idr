-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the triplestore server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module TriplestoreABI.Transitions

import TriplestoreABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidStoreTransition : StoreState -> StoreState -> Type where
  ||| From Idle to Ready.
  IdleToReady : ValidStoreTransition STIdle STReady
  ||| From Ready to Transaction.
  ReadyToTransaction : ValidStoreTransition STReady STTransaction
  ||| From Ready to Importing.
  ReadyToImporting : ValidStoreTransition STReady STImporting
  ||| From Ready to Closing.
  ReadyToClosing : ValidStoreTransition STReady STClosing
  ||| From Transaction to Ready: commit/rollback.
  TransactionToReady : ValidStoreTransition STTransaction STReady
  ||| From Importing to Ready.
  ImportingToReady : ValidStoreTransition STImporting STReady
  ||| From Closing to Idle.
  ClosingToIdle : ValidStoreTransition STClosing STIdle

||| A run of the server: one allowed change after another.
public export
data Run : StoreState -> StoreState -> Type where
  Done : Run s s
  (::) : ValidStoreTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : StoreState) -> Run STIdle s
reached STIdle = Done
reached STReady = IdleToReady :: Done
reached STTransaction = IdleToReady :: ReadyToTransaction :: Done
reached STImporting = IdleToReady :: ReadyToImporting :: Done
reached STClosing = IdleToReady :: ReadyToClosing :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : StoreState) -> (t : StoreState ** ValidStoreTransition s t)
neverStuck STIdle = (_ ** IdleToReady)
neverStuck STReady = (_ ** ReadyToTransaction)
neverStuck STTransaction = (_ ** TransactionToReady)
neverStuck STImporting = (_ ** ImportingToReady)
neverStuck STClosing = (_ ** ClosingToIdle)
