#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QVariantList>

class StoreService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList todos READ todos NOTIFY todosChanged)
    Q_PROPERTY(int pendingTodoCount READ pendingTodoCount NOTIFY todosChanged)
    Q_PROPERTY(QString noteText READ noteText WRITE setNoteText NOTIFY noteTextChanged)

public:
    explicit StoreService(QObject *parent = nullptr);

    QString configDir() const { return m_configDir; }

    QVariantList todos() const;
    int pendingTodoCount() const;
    QString noteText() const { return m_noteText; }

    Q_INVOKABLE void addTodo(const QString &text);
    Q_INVOKABLE void toggleTodo(const QString &id);
    Q_INVOKABLE void removeTodo(const QString &id);

    Q_INVOKABLE void setNoteText(const QString &text);

    Q_INVOKABLE QVariant configValue(const QString &key, const QVariant &fallback = {}) const;
    Q_INVOKABLE void setConfigValue(const QString &key, const QVariant &value);

Q_SIGNALS:
    void todosChanged();
    void noteTextChanged();
    void configChanged(const QString &key, const QVariant &value);

private:
    void ensureDir();
    void loadAll();
    void saveTodos();
    void saveNote();
    void saveConfig();

    static QByteArray readJsonFile(const QString &path);
    static bool writeJsonAtomic(const QString &path, const QByteArray &data);

    QString m_configDir;
    QJsonObject m_config;
    QJsonArray m_todos;
    QString m_noteText;
};
