/*
 * SPDX-FileCopyrightText: 2026 Kai Uwe Broulik <kde@broulik.de>
 *
 * SPDX-License-Identifier: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL
 */

#pragma once

#include <QString>

class QUuid;

namespace Efivar
{

// Global string variables (e.g. PlatformLang) are NUL-terminated ASCII/UTF-8.
QString readGlobalVariable(const QString &name);

// Boot Loader Interface variables are NUL-terminated UTF-16LE.
QString readLoaderVariable(const QString &name);

};