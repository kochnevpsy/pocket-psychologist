#!/usr/bin/env bash
# Проверяет, что в репозиторий не попали ключи подписи и пароли.
# Использование:
#   bash scripts/check-secrets.sh            # только файлы, подготовленные к коммиту
#   bash scripts/check-secrets.sh --all      # все файлы репозитория (режим CI)
set -euo pipefail

MODE="${1:---staged}"

# Имена файлов, которых в репозитории быть не должно.
NAME_RE='(^|/)(keystore\.properties|.*\.(p12|jks|keystore|pfx|pem|key|b64|age|enc))$'

# Содержимое, которое выдаёт реальный ключ или реальный пароль.
TEXT_RE='BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY'
TEXT_RE="$TEXT_RE"'|storePassword=[^[:space:]]{3,}'
TEXT_RE="$TEXT_RE"'|keyPassword=[^[:space:]]{3,}'
TEXT_RE="$TEXT_RE"'|storePassword[[:space:]]*=[[:space:]]*"[^"]{3,}"'
TEXT_RE="$TEXT_RE"'|keyPassword[[:space:]]*=[[:space:]]*"[^"]{3,}"'
TEXT_RE="$TEXT_RE"'|Password:[[:space:]]*[^[:space:]]{3,}'

# Файлы, где упоминание этих слов допустимо: шаблоны, документация, сами скрипты.
ALLOW_RE='(^|/)(keystore\.properties\.example|SECURITY\.md|README\.md|scripts/check-secrets\.(sh|ps1))$'

in_git=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  in_git=1
fi

list_files() {
  if [ "$MODE" = "--all" ]; then
    if [ "$in_git" = "1" ]; then
      git ls-files -z
    else
      find . -type f -not -path './.git/*' -print0
    fi
  else
    if [ "$in_git" = "1" ]; then
      git diff --cached --name-only --diff-filter=ACM -z
    else
      find . -type f -not -path './.git/*' -print0
    fi
  fi
}

fail=0

while IFS= read -r -d '' file; do
  [ -n "$file" ] || continue
  rel="${file#./}"

  if printf '%s' "$rel" | grep -Eq "$NAME_RE"; then
    if ! printf '%s' "$rel" | grep -Eq "$ALLOW_RE"; then
      echo "ОШИБКА: файл с ключом попал в репозиторий: $rel" >&2
      fail=1
      continue
    fi
  fi

  if [ -f "$file" ] && grep -Iq . "$file" 2>/dev/null; then
    if grep -nE "$TEXT_RE" "$file" >/dev/null 2>&1; then
      if ! printf '%s' "$rel" | grep -Eq "$ALLOW_RE"; then
        echo "ОШИБКА: в файле $rel найдены признаки ключа или пароля:" >&2
        grep -nE "$TEXT_RE" "$file" | sed 's/^/    /' | cut -c1-160 >&2
        fail=1
      fi
    fi
  fi
done < <(list_files)

if [ "$fail" -ne 0 ]; then
  echo "" >&2
  echo "Коммит остановлен. Уберите ключи из репозитория." >&2
  echo "Ключи храните вне проекта, см. SECURITY.md." >&2
  exit 1
fi

echo "OK: ключей и паролей в репозитории не найдено."
