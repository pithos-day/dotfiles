#!/bin/bash

link_file() {
    link_file="$(pwd)/${1}"
    file_name="$(basename ${1})"
    link_target="${2}/$file_name"
    if [[ -L "$link_target" ]]; then
        echo -e "$file_name \033[32malready linked\033[0m"
        return
    fi
    if [[ -f "$link_target" ]]; then
        echo -e "$file_name \033[31mexists\033[0m"
        return
    fi
    # create symbolic link
    ln -s "$link_file" "$link_target" && echo -e "$file_name \033[32mlinked\033[0m"
}

link_file "bash/.bashrc" "$HOME"
link_file "bash/.bash_profile" "$HOME"

link_file "foot" "$HOME/.config"
link_file "nvim" "$HOME/.config"
link_file "Thunar" "$HOME/.config"
link_file "waybar" "$HOME/.config"
link_file "progctl" "$HOME/.config"
link_file "eww" "$HOME/.config"
link_file "gtklock" "$HOME/.config"
link_file "tofi" "$HOME/.config"
link_file "niri" "$HOME/.config"
link_file "moonshade" "$HOME/.config"

mkdir -p "$HOME/.local/bin"
link_file "bin/powermenu" "$HOME/.local/bin"

mkdir -p "$HOME/.claude"
link_file "claude/CLAUDE.md" "$HOME/.claude"

# link agent skills
# ~/.agents/skills: opencode, codex など / ~/.claude/skills: claude code

# claude code では組み込みの skill-creator と重複するスキルを除外する
claude_excluded_skills=("review-skill")

for skills_dir in "$HOME/.agents/skills" "$HOME/.claude/skills"; do
    mkdir -p "$skills_dir"
    for skill in agents/skills/*/; do
        skill_name="$(basename "$skill")"
        if [[ "$skills_dir" == "$HOME/.claude/skills" && " ${claude_excluded_skills[*]} " == *" $skill_name "* ]]; then
            continue
        fi
        link_file "agents/skills/$skill_name" "$skills_dir"
    done
done
