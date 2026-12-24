-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the ptp server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module PTPABI.Transitions

import PTP.Types

%default total

||| The state changes that the server allows.
public export
data ValidPortTransition : PortState -> PortState -> Type where
  ||| From Initializing to Faulty: 1.
  InitializingToFaulty : ValidPortTransition Initializing Faulty
  ||| From Initializing to Disabled: 2.
  InitializingToDisabled : ValidPortTransition Initializing Disabled
  ||| From Initializing to Listening: POWERUP/INITIALIZE.
  InitializingToListening : ValidPortTransition Initializing Listening
  ||| From Faulty to Initializing: FAULT_CLEARED.
  FaultyToInitializing : ValidPortTransition Faulty Initializing
  ||| From Faulty to Disabled.
  FaultyToDisabled : ValidPortTransition Faulty Disabled
  ||| From Disabled to Initializing: ENABLE.
  DisabledToInitializing : ValidPortTransition Disabled Initializing
  ||| From Disabled to Faulty.
  DisabledToFaulty : ValidPortTransition Disabled Faulty
  ||| From Listening to Faulty.
  ListeningToFaulty : ValidPortTransition Listening Faulty
  ||| From Listening to Disabled.
  ListeningToDisabled : ValidPortTransition Listening Disabled
  ||| From Listening to PreMaster: DECISION_CODE = MASTER.
  ListeningToPreMaster : ValidPortTransition Listening PreMaster
  ||| From Listening to Passive: 6.
  ListeningToPassive : ValidPortTransition Listening Passive
  ||| From Listening to Uncalibrated: DECISION_CODE = SLAVE.
  ListeningToUncalibrated : ValidPortTransition Listening Uncalibrated
  ||| From PreMaster to Faulty.
  PreMasterToFaulty : ValidPortTransition PreMaster Faulty
  ||| From PreMaster to Disabled.
  PreMasterToDisabled : ValidPortTransition PreMaster Disabled
  ||| From PreMaster to Master: QUALIFICATION_TIMEOUT.
  PreMasterToMaster : ValidPortTransition PreMaster Master
  ||| From Master to Faulty.
  MasterToFaulty : ValidPortTransition Master Faulty
  ||| From Master to Disabled.
  MasterToDisabled : ValidPortTransition Master Disabled
  ||| From Master to Listening: ANNOUNCE_RECEIPT_TIMEOUT.
  MasterToListening : ValidPortTransition Master Listening
  ||| From Passive to Faulty.
  PassiveToFaulty : ValidPortTransition Passive Faulty
  ||| From Passive to Disabled.
  PassiveToDisabled : ValidPortTransition Passive Disabled
  ||| From Passive to Listening: 3.
  PassiveToListening : ValidPortTransition Passive Listening
  ||| From Uncalibrated to Faulty.
  UncalibratedToFaulty : ValidPortTransition Uncalibrated Faulty
  ||| From Uncalibrated to Disabled.
  UncalibratedToDisabled : ValidPortTransition Uncalibrated Disabled
  ||| From Uncalibrated to Slave: MASTER_CLOCK_SELECTED.
  UncalibratedToSlave : ValidPortTransition Uncalibrated Slave
  ||| From Slave to Faulty.
  SlaveToFaulty : ValidPortTransition Slave Faulty
  ||| From Slave to Disabled.
  SlaveToDisabled : ValidPortTransition Slave Disabled
  ||| From Slave to Listening: ANNOUNCE_RECEIPT_TIMEOUT.
  SlaveToListening : ValidPortTransition Slave Listening

||| A run of the server: one allowed change after another.
public export
data Run : PortState -> PortState -> Type where
  Done : Run s s
  (::) : ValidPortTransition a b -> Run b c -> Run a c

||| Every state can be reached from Initializing.
public export
reached : (s : PortState) -> Run Initializing s
reached Initializing = Done
reached Faulty = InitializingToFaulty :: Done
reached Disabled = InitializingToDisabled :: Done
reached Listening = InitializingToListening :: Done
reached PreMaster = InitializingToListening :: ListeningToPreMaster :: Done
reached Master = InitializingToListening :: ListeningToPreMaster :: PreMasterToMaster :: Done
reached Passive = InitializingToListening :: ListeningToPassive :: Done
reached Uncalibrated = InitializingToListening :: ListeningToUncalibrated :: Done
reached Slave = InitializingToListening :: ListeningToUncalibrated :: UncalibratedToSlave :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : PortState) -> (t : PortState ** ValidPortTransition s t)
neverStuck Initializing = (_ ** InitializingToFaulty)
neverStuck Faulty = (_ ** FaultyToInitializing)
neverStuck Disabled = (_ ** DisabledToInitializing)
neverStuck Listening = (_ ** ListeningToFaulty)
neverStuck PreMaster = (_ ** PreMasterToFaulty)
neverStuck Master = (_ ** MasterToFaulty)
neverStuck Passive = (_ ** PassiveToFaulty)
neverStuck Uncalibrated = (_ ** UncalibratedToFaulty)
neverStuck Slave = (_ ** SlaveToFaulty)
