/*
 * SPDX-FileCopyrightText: 2026 Kai Uwe Broulik <kde@broulik.de>
 *
 * SPDX-License-Identifier: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL
 */

#include "efivar.h"

#include "plasmasetup_debug.h"

#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <memory>

#include <efivar/efivar-types.h>
#include <efivar/efivar.h>

namespace Efivar
{

namespace
{
// EFI variables use different encodings depending on the variable: global string
// variables such as PlatformLang are NUL-terminated ASCII, while the Boot Loader
// Interface variables are NUL-terminated UTF-16LE.
enum class Encoding {
    Utf8,
    Utf16LE,
};
}

static QString readVariable(efi_guid_t guid, const QString &name, Encoding encoding)
{
    if (!efi_variables_supported()) {
        qCDebug(PlasmaSetup) << "EFI variables are not supported";
        return {};
    }

    uint8_t *data = nullptr;
    size_t dataSize = 0;
    uint32_t attributes = 0;

    const int result = efi_get_variable(guid, qPrintable(name), &data, &dataSize, &attributes);
    if (result != 0) {
        if (errno == ENOENT) {
            qCDebug(PlasmaSetup) << "EFI variable" << name << "is not set.";
        } else {
            qCWarning(PlasmaSetup) << "Failed to read" << name << "EFI variable:" << strerror(errno);
        }
        return {};
    }

    const std::unique_ptr<uint8_t, decltype(&std::free)> dataPtr(data, &std::free);
    if (dataSize == 0) {
        qCWarning(PlasmaSetup) << "EFI variable" << name << "is empty.";
        return {};
    }

    if (encoding == Encoding::Utf16LE) {
        if (dataSize % sizeof(char16_t) != 0) {
            qCWarning(PlasmaSetup) << "EFI variable" << name << "has an invalid size:" << dataSize;
            return {};
        }

        const auto *utf16Data = reinterpret_cast<const char16_t *>(dataPtr.get());
        const auto utf16DataCount = qsizetype(dataSize / sizeof(char16_t));
        const bool hasTerminator = utf16Data[utf16DataCount - 1] == u'\0';
        if (!hasTerminator) {
            qCWarning(PlasmaSetup) << "EFI variable" << name << "is missing its NUL terminator.";
        }

        return QString::fromUtf16(utf16Data, hasTerminator ? utf16DataCount - 1 : utf16DataCount);
    }

    // PlatformLang and similar global variables are NUL-terminated ASCII (UTF-8 is a superset).
    const auto *utf8Data = reinterpret_cast<const char *>(dataPtr.get());
    const bool hasTerminator = utf8Data[dataSize - 1] == '\0';
    if (!hasTerminator) {
        qCWarning(PlasmaSetup) << "EFI variable" << name << "is missing its NUL terminator.";
    }

    return QString::fromUtf8(utf8Data, hasTerminator ? qsizetype(dataSize) - 1 : qsizetype(dataSize));
}

static QString readVariable(const QString &guidString, const QString &name, Encoding encoding)
{
    efi_guid_t guid{};
    if (efi_str_to_guid(qPrintable(guidString), &guid) != 0) {
        qCWarning(PlasmaSetup) << "Failed to parse Boot Loader Interface EFI GUID:" << strerror(errno);
        return {};
    }

    return readVariable(guid, name, encoding);
}

QString readGlobalVariable(const QString &name)
{
    return readVariable(EFI_GLOBAL_GUID, name, Encoding::Utf8);
}

QString readLoaderVariable(const QString &name)
{
    // Vendor GUID used by all Boot Loader Interface variables (e.g. systemd-boot).
    // See https://systemd.io/BOOT_LOADER_INTERFACE/
    return readVariable(QStringLiteral("4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"), name, Encoding::Utf16LE);
}

} // namespace Efivar