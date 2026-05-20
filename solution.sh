#!/usr/bin/env bash

set -o pipefail

# Функция вывода справки
usage() {
    cat <<EOF
Usage: $0 [OPTION]... [FILE]...
Удлинение файлов с указанным суффиксом до заданной длины путём добавления копий файла-наполнителя.

Если аргументы FILE не указаны, обрабатываются все обычные файлы в текущем каталоге,
имена которых заканчиваются на SUFFIX.

Параметры:
  -s, --suffix SUFFIX   обязательный суффикс (например, .txt)
  -l, --length LENGTH   обязательная целевая длина в байтах (положительное целое)
  -f, --file FILE       обязательный путь к файлу-наполнителю (должен быть непустым)
  -h, --help            показать эту справку и выйти
EOF
}

# Разбор опций командной строки
SUFFIX=""
LENGTH=""
FILL_FILE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        -s|--suffix)
            SUFFIX="$2"
            shift 2
            ;;
        -l|--length)
            LENGTH="$2"
            shift 2
            ;;
        -f|--file)
            FILL_FILE="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            break
            ;;
        -*)
            echo "Неизвестная опция: $1" >&2
            usage >&2
            exit 1
            ;;
        *)
            # Конец опций, остальное — имена файлов
            break
            ;;
    esac
done

# Проверка наличия обязательных аргументов
if [[ -z "$SUFFIX" || -z "$LENGTH" || -z "$FILL_FILE" ]]; then
    echo "Отсутствуют обязательные аргументы." >&2
    usage >&2
    exit 1
fi

# Длина должна быть положительным целым числом
if ! [[ "$LENGTH" =~ ^[0-9]+$ ]] || [[ "$LENGTH" -eq 0 ]]; then
    echo "Длина должна быть положительным целым числом." >&2
    exit 1
fi

# Проверка файла-наполнителя: существует, обычный файл, не пустой
if [[ ! -f "$FILL_FILE" ]]; then
    echo "Файл-наполнитель не существует или не является обычным файлом: $FILL_FILE" >&2
    exit 1
fi

FILL_SIZE=$(stat -c %s "$FILL_FILE")
if [[ "$FILL_SIZE" -eq 0 ]]; then
    echo "Файл-наполнитель пуст. Удлинение невозможно." >&2
    exit 1
fi

# Формируем список файлов для обработки
if [[ $# -eq 0 ]]; then
    # Нет позиционных аргументов — берём всё содержимое текущего каталога
    FILES=(*)
else
    # Используем переданные имена файлов
    FILES=("$@")
fi

# Обработка каждого файла
for file in "${FILES[@]}"; do
    # Пропускаем не-обычные файлы (директории, симлинки и т.п.)
    [[ -f "$file" ]] || continue
    # Проверяем окончание на заданный суффикс
    [[ "$file" == *"$SUFFIX" ]] || continue

    CURRENT_SIZE=$(stat -c %s "$file")
    # Если уже достигли или превысили нужную длину — пропускаем
    if [[ "$CURRENT_SIZE" -ge "$LENGTH" ]]; then
        continue
    fi

    NEED=$(( LENGTH - CURRENT_SIZE ))
    # Количество целых копий, которые нужно дописать: ceil(NEED / FILL_SIZE)
    NUM_COPIES=$(( (NEED + FILL_SIZE - 1) / FILL_SIZE ))

    # Дописываем необходимое число копий
    for ((i = 0; i < NUM_COPIES; i++)); do
        cat "$FILL_FILE" >> "$file"
    done

    NEW_SIZE=$(stat -c %s "$file")
    echo "Файл $file расширен с $CURRENT_SIZE до $NEW_SIZE байт"
done