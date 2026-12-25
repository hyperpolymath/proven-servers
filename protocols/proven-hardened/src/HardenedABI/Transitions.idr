-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the hardened server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module HardenedABI.Transitions

import HardenedABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidServerTransition : ServerState -> ServerState -> Type where
  ||| From Idle to Hardening.
  IdleToHardening : ValidServerTransition HSIdle HSHardening
  ||| From Hardening to Active.
  HardeningToActive : ValidServerTransition HSHardening HSActive
  ||| From Hardening to Shutdown.
  HardeningToShutdown : ValidServerTransition HSHardening HSShutdown
  ||| From Active to Auditing.
  ActiveToAuditing : ValidServerTransition HSActive HSAuditing
  ||| From Active to Shutdown.
  ActiveToShutdown : ValidServerTransition HSActive HSShutdown
  ||| From Auditing to Active.
  AuditingToActive : ValidServerTransition HSAuditing HSActive
  ||| From Auditing to Shutdown.
  AuditingToShutdown : ValidServerTransition HSAuditing HSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidServerTransition HSShutdown HSIdle

||| A run of the server: one allowed change after another.
public export
data Run : ServerState -> ServerState -> Type where
  Done : Run s s
  (::) : ValidServerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ServerState) -> Run HSIdle s
reached HSIdle = Done
reached HSHardening = IdleToHardening :: Done
reached HSActive = IdleToHardening :: HardeningToActive :: Done
reached HSAuditing = IdleToHardening :: HardeningToActive :: ActiveToAuditing :: Done
reached HSShutdown = IdleToHardening :: HardeningToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ServerState) -> (t : ServerState ** ValidServerTransition s t)
neverStuck HSIdle = (_ ** IdleToHardening)
neverStuck HSHardening = (_ ** HardeningToActive)
neverStuck HSActive = (_ ** ActiveToAuditing)
neverStuck HSAuditing = (_ ** AuditingToActive)
neverStuck HSShutdown = (_ ** ShutdownToIdle)
