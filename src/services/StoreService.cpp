#include "StoreService.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>

StoreService::StoreService(QObject *parent)
    : QObject(parent)
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    m_configDir = base + QStringLiteral("/future-island");
    ensureDir();
    loadAll();
}

void StoreService::ensureDir()
{
    QDir().mkpath(m_configDir);
    QDir().mkpath(m_configDir + QStringLiteral("/widgets"));
}

QByteArray StoreService::readJsonFile(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return file.readAll();
}

bool StoreService::writeJsonAtomic(const QString &path, const QByteArray &data)
{
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    if (file.write(data) != data.size()) {
        file.cancelWriting();
        return false;
    }
    return file.commit();
}

void StoreService::loadAll()
{
    // Load config
    const QString configPath = m_configDir + QStringLiteral("/config.json");
    if (QFile::exists(configPath)) {
        const auto doc = QJsonDocument::fromJson(readJsonFile(configPath));
        if (doc.isObject()) {
            m_config = doc.object();
        }
    } else {
        m_config = QJsonObject{
            {QStringLiteral("glassOpacity"), 0.62},
            {QStringLiteral("dwellMs"), 70},
            {QStringLiteral("collapseDelayMs"), 280},
            {QStringLiteral("autoHide"), true},
            {QStringLiteral("blurEnabled"), true},
            {QStringLiteral("screenName"), QString()}
        };
        saveConfig();
    }

    // Load todos
    const QString todosPath = m_configDir + QStringLiteral("/todos.json");
    if (QFile::exists(todosPath)) {
        const auto doc = QJsonDocument::fromJson(readJsonFile(todosPath));
        if (doc.isArray()) {
            m_todos = doc.array();
        }
    } else {
        m_todos = QJsonArray{
            QJsonObject{
                {QStringLiteral("id"), QStringLiteral("seed-1")},
                {QStringLiteral("text"), QStringLiteral("发出初稿")},
                {QStringLiteral("done"), false}
            },
            QJsonObject{
                {QStringLiteral("id"), QStringLiteral("seed-2")},
                {QStringLiteral("text"), QStringLiteral("确认交付清单")},
                {QStringLiteral("done"), false}
            },
            QJsonObject{
                {QStringLiteral("id"), QStringLiteral("seed-3")},
                {QStringLiteral("text"), QStringLiteral("自定义我的第一个 Widget")},
                {QStringLiteral("done"), false}
            }
        };
        saveTodos();
    }

    // Load sticky note
    const QString notePath = m_configDir + QStringLiteral("/note.json");
    if (QFile::exists(notePath)) {
        const auto doc = QJsonDocument::fromJson(readJsonFile(notePath));
        if (doc.isObject()) {
            m_noteText = doc.object().value(QStringLiteral("text")).toString();
        }
    } else {
        m_noteText = QStringLiteral("封面用第二版\n顶部一碰展开工作台");
        saveNote();
    }
}

void StoreService::saveConfig()
{
    writeJsonAtomic(m_configDir + QStringLiteral("/config.json"),
                    QJsonDocument(m_config).toJson(QJsonDocument::Indented));
}

void StoreService::saveTodos()
{
    writeJsonAtomic(m_configDir + QStringLiteral("/todos.json"),
                    QJsonDocument(m_todos).toJson(QJsonDocument::Indented));
}

void StoreService::saveNote()
{
    const QJsonObject obj{{QStringLiteral("text"), m_noteText}};
    writeJsonAtomic(m_configDir + QStringLiteral("/note.json"),
                    QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

QVariantList StoreService::todos() const
{
    QVariantList list;
    list.reserve(m_todos.size());
    for (const auto &val : m_todos) {
        if (val.isObject()) {
            list.append(val.toObject().toVariantMap());
        }
    }
    return list;
}

int StoreService::pendingTodoCount() const
{
    int count = 0;
    for (const auto &val : m_todos) {
        if (val.isObject() && !val.toObject().value(QStringLiteral("done")).toBool()) {
            ++count;
        }
    }
    return count;
}

void StoreService::addTodo(const QString &text)
{
    const QString trimmed = text.trimmed();
    if (trimmed.isEmpty()) {
        return;
    }
    QJsonObject item;
    item.insert(QStringLiteral("id"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    item.insert(QStringLiteral("text"), trimmed);
    item.insert(QStringLiteral("done"), false);
    m_todos.prepend(item);
    saveTodos();
    Q_EMIT todosChanged();
}

void StoreService::toggleTodo(const QString &id)
{
    for (int i = 0; i < m_todos.size(); ++i) {
        QJsonObject obj = m_todos.at(i).toObject();
        if (obj.value(QStringLiteral("id")).toString() == id) {
            obj.insert(QStringLiteral("done"), !obj.value(QStringLiteral("done")).toBool());
            m_todos[i] = obj;
            saveTodos();
            Q_EMIT todosChanged();
            return;
        }
    }
}

void StoreService::removeTodo(const QString &id)
{
    for (int i = 0; i < m_todos.size(); ++i) {
        if (m_todos.at(i).toObject().value(QStringLiteral("id")).toString() == id) {
            m_todos.removeAt(i);
            saveTodos();
            Q_EMIT todosChanged();
            return;
        }
    }
}

void StoreService::setNoteText(const QString &text)
{
    if (m_noteText == text) {
        return;
    }
    m_noteText = text;
    saveNote();
    Q_EMIT noteTextChanged();
}

QVariant StoreService::configValue(const QString &key, const QVariant &fallback) const
{
    if (!m_config.contains(key)) {
        return fallback;
    }
    return m_config.value(key).toVariant();
}

void StoreService::setConfigValue(const QString &key, const QVariant &value)
{
    const QJsonValue jsonVal = QJsonValue::fromVariant(value);
    if (m_config.value(key) == jsonVal) {
        return;
    }
    m_config.insert(key, jsonVal);
    saveConfig();
    Q_EMIT configChanged(key, value);
}
