#!/usr/bin/env bash
#
# Updates the version files of one source from version-sources.yaml to the
# version label of its images.
#
# Usage: update-versions.sh <source>
#
# Writes "title" and "body" for the pull request to $GITHUB_OUTPUT, if set.

set -euo pipefail

export SOURCE="${1:?Usage: update-versions.sh <source>}"
config="version-sources.yaml"
channels_path="projects/beach/channels"

if [ "$(yq 'has(strenv(SOURCE))' "$config")" != "true" ]; then
    echo "Unknown source \"${SOURCE}\" in ${config}" >&2
    exit 1
fi

mapfile -t channels < <(yq '.[strenv(SOURCE)].channels[]' "$config")
mapfile -t entries < <(yq '.[strenv(SOURCE)].files | to_entries[] | .key + " " + .value' "$config")

changes=()
changed_files=()

for entry in "${entries[@]}"; do
    read -r file image <<<"$entry"

    # The tags are multi-arch indexes; any platform carries the same label.
    version="$(skopeo inspect --override-os linux --override-arch amd64 --config "docker://${image}" \
        | jq -r '.config.Labels["org.opencontainers.image.version"] // empty')"

    # Never write an empty or odd value into a file Beach deploys from.
    if [[ ! "$version" =~ ^v?[0-9]+(\.[0-9]+)*([.+-][0-9A-Za-z.-]+)?$ ]]; then
        echo "Image ${image} has no usable version label (got \"${version}\")" >&2
        exit 1
    fi
    echo "${image}: ${version}"

    for channel in "${channels[@]}"; do
        path="${channels_path}/${channel}/versions/${file}.txt"
        old_version="$(cat "$path" 2>/dev/null || true)"
        if [ "$old_version" != "$version" ]; then
            echo "$version" >"$path"
            changes+=("- \`${channel}/${file}\`: ${old_version:-(new)} → ${version}")
            changed_files+=("${file} ${old_version:-(new)} ${version}")
        fi
    done
done

if [ ${#changes[@]} -eq 0 ]; then
    echo "All version files of ${SOURCE} are up to date."
fi

# Same file and versions in every channel: name them in the title.
mapfile -t distinct < <(printf '%s\n' "${changed_files[@]}" | sort -u)
if [ ${#changed_files[@]} -gt 0 ] && [ ${#distinct[@]} -eq 1 ]; then
    read -r file old_version version <<<"${distinct[0]}"
    title="Update ${file} version from ${old_version} to ${version}"
else
    title="Update ${SOURCE} versions"
fi

# shellcheck disable=SC2016 # the backticks are Markdown
body="$(printf 'This updates the version files of `%s` to the images built last:\n\n' "$SOURCE"; printf '%s\n' "${changes[@]}")"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
    {
        echo "title=${title}"
        echo "body<<EOF_BODY"
        echo "$body"
        echo "EOF_BODY"
    } >>"$GITHUB_OUTPUT"
else
    echo "$title"
    echo "$body"
fi
