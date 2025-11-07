#!/bin/bash


CYAN='\033[0;36m'
NC='\033[0m' # No Color


# Check for jq
if ! command -v jq &> /dev/null; then
    echo "Error: 'jq' is required but not installed. Please install jq and try again."
    exit 1
fi

# List JSON files
echo "📚 Available course files:"
json_files=(*.json)
select file in "${json_files[@]}"; do
    if [[ -n "$file" ]]; then
        break
    fi
done

course_name=$(jq -r '.course' "$file")
students=()
while IFS= read -r name; do
    clean_name=$(echo "$name" | tr -d '\r' | xargs)
    students+=("$clean_name")
done < <(jq -r '.students[]' "$file")

mkdir -p "$course_name"
date_str=$(date +"%Y-%m-%d")
output_file="$course_name/${course_name}_attendance_$date_str.json"

main_menu() {
    clear
    echo "📋 Attendance System for $course_name"
    echo "1) Take Attendance"
    echo "2) Edit Today's Attendance"
    echo "3) Reports"
    read -p "Choose an option (1/2/3): " main_choice

    case $main_choice in
        1) take_attendance ;;
        2) edit_attendance ;;
        3) report_menu ;;
        *) echo "Invalid option." ;;
    esac
}

take_attendance() {
    declare -A attendance
    for student in "${students[@]}"; do
        clear
        echo "🧑 Student: $student"
        echo "1) Present"
        echo "2) Absent"
        echo "3) Late"
        read -p "Enter choice (1/2/3): " choice
        case $choice in
            1) attendance["$student"]="Present" ;;
            2) attendance["$student"]="Absent" ;;
            3) attendance["$student"]="Late" ;;
            *) attendance["$student"]="Absent" ;;
        esac
    done

    write_attendance_json "${attendance[@]}"
    echo "✅ Attendance saved to $output_file"
}

write_attendance_json() {
    {
        echo "{"
        echo "  \"course\": \"$course_name\","
        echo "  \"date\": \"$date_str\","
        echo "  \"attendance\": {"
        for student in "${!attendance[@]}"; do
            echo "    \"${student}\": \"${attendance[$student]}\","
        done | sed '$ s/,$//'
        echo "  }"
        echo "}"
    } > "$output_file"

    jq . "$output_file" > "${output_file}.tmp" && mv "${output_file}.tmp" "$output_file"
}

edit_attendance() {



    if [[ ! -f "$output_file" ]]; then
        echo "⚠️ No attendance file found for today."
        return
    fi

    declare -A attendance
    for student in "${students[@]}"; do
        status=$(jq -r ".attendance.\"$student\"" "$output_file")
        attendance["$student"]="$status"
    done

    while true; do
        read -p "Enter student name to edit (or 'done' to finish): " edit_name
        [[ "$edit_name" == "done" ]] && break
        if [[ -n "${attendance[$edit_name]}" ]]; then
            echo "Current status: ${attendance[$edit_name]}"
            echo "1) Present"
            echo "2) Absent"
            echo "3) Late"
            read -p "Enter new status (1/2/3): " new_choice
            case $new_choice in
                1) attendance["$edit_name"]="Present" ;;
                2) attendance["$edit_name"]="Absent" ;;
                3) attendance["$edit_name"]="Late" ;;
                *) echo "Invalid choice. No change made." ;;
            esac
        else
            echo "Student \"$edit_name\" not found."
        fi
    done

    write_attendance_json "${attendance[@]}"
    echo "✏️ Attendance updated in $output_file"
}

report_menu() {
    echo "📊 Reports"
    echo "1) Attendance % for a specific student"
    echo "2) Overall attendance for all students"
    echo "3) Students with ≥30% Late/Absent"
    read -p "Choose report type (1/2/3): " report_choice

    case $report_choice in
        1) report_student ;;
        2) report_overall ;;
        3) report_flags ;;
        *) echo "Invalid report option." ;;
    esac
}

report_student() {
    read -p "Enter student name: " student_name
    total=0
    present=0
    for f in "$course_name"/*.json; do
        status=$(jq -r ".attendance.\"$student_name\"" "$f")
        [[ "$status" != "null" ]] && ((total++))
        [[ "$status" == "Present" ]] && ((present++))
    done
    if (( total > 0 )); then
        percent=$((100 * present / total))
        echo "$student_name was present $percent% of the time ($present/$total)"
    else
        echo "No records found for $student_name."
    fi
}

report_overall() {
    declare -A counts
    declare -A totals
    for f in "$course_name"/*.json; do
        for student in "${students[@]}"; do
            status=$(jq -r ".attendance.\"$student\"" "$f")
            [[ "$status" != "null" ]] && ((totals["$student"]++))
            [[ "$status" == "Present" ]] && ((counts["$student"]++))
        done
    done

    echo "📈 Overall Attendance:"
    for student in "${students[@]}"; do
        total=${totals["$student"]}
        present=${counts["$student"]}
        if (( total > 0 )); then
            percent=$((100 * present / total))
            echo "$student: $percent% ($present/$total)"
        else
            echo "$student: No records"
        fi
    done
}

report_flags() {
    echo "🚨 Students with ≥30% Late/Absent:"
    for student in "${students[@]}"; do
        total=0
        issues=0
        for f in "$course_name"/*.json; do
            status=$(jq -r ".attendance.\"$student\"" "$f")
            [[ "$status" != "null" ]] && ((total++))
            [[ "$status" == "Late" || "$status" == "Absent" ]] && ((issues++))
        done
        if (( total > 0 )); then
            percent=$((100 * issues / total))
            if (( percent >= 30 )); then
                echo "$student: $percent% Late/Absent ($issues/$total)"
            fi
        fi
    done
}

main_menu
