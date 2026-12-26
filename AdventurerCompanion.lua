-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

-- Composition root: all modules are loaded in dependency order by the TOC.
-- Keep game logic, UI construction and optional integrations in their modules.
AC.App = AC.Windows.Create()
AC.App.Exchange = AC.ExchangePanel.Attach(AC.App)
AC.App.Upgrades = AC.UpgradeSlots.Attach(AC.App)
AC.App.Mail = AC.MailPanel.Create()
AC.App.Training = AC.TrainingPanel.Attach(AC.App)
AC.App.Notes = AC.AdventureNotes.Create(AC.App)
AC.Windows.EnableFocus(AC.App)
AC.Windows.EnableGroupDragging(AC.App)
AC.ProtectedTooltips.Start()
AC.Collection.Start(AC.App.RefreshVisible)
AC.Commands.Register(AC.App)
AC.Ellesmere.Register(AC.App)
AC.DataBroker.Start(AC.App)
