# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_03_120100) do
  create_table "blocked_names", force: :cascade do |t|
    t.integer "player_id", null: false
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["normalized_name"], name: "index_blocked_names_on_normalized_name", unique: true
    t.index ["player_id"], name: "index_blocked_names_on_player_id", unique: true
    t.check_constraint "length(name) BETWEEN 3 AND 20 AND name = trim(name)", name: "blocked_names_name_rules"
  end

  create_table "cryptic_types", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.integer "points", default: 100, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_cryptic_types_on_key", unique: true
    t.check_constraint "points BETWEEN 10 AND 1000", name: "cryptic_types_points_range"
  end

  create_table "cryptics", force: :cascade do |t|
    t.string "source_id", null: false
    t.text "statement", null: false
    t.string "enumeration", null: false
    t.string "answer", null: false
    t.json "definitions", default: [], null: false
    t.json "indicators", default: [], null: false
    t.json "material", default: [], null: false
    t.integer "cryptic_type_id", null: false
    t.integer "difficulty_id", null: false
    t.text "help_text"
    t.text "explanation"
    t.string "author"
    t.string "origin", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "deactivated_by_sync", default: false, null: false
    t.boolean "daily_eligible", default: true, null: false
    t.index ["active"], name: "index_cryptics_on_active"
    t.index ["cryptic_type_id"], name: "index_cryptics_on_cryptic_type_id"
    t.index ["difficulty_id"], name: "index_cryptics_on_difficulty_id"
    t.index ["source_id"], name: "index_cryptics_on_source_id", unique: true
    t.check_constraint "json_type(definitions) = 'array'", name: "cryptics_definitions_is_array"
    t.check_constraint "json_type(indicators) = 'array'", name: "cryptics_indicators_is_array"
    t.check_constraint "json_type(material) = 'array'", name: "cryptics_material_is_array"
    t.check_constraint "length(trim(statement)) > 0 AND length(trim(answer)) > 0", name: "cryptics_statement_and_answer_not_blank"
  end

  create_table "daily_cryptics", force: :cascade do |t|
    t.date "date", null: false
    t.integer "cryptic_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cryptic_id"], name: "index_daily_cryptics_on_cryptic_id"
    t.index ["date"], name: "index_daily_cryptics_on_date", unique: true
  end

  create_table "difficulties", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.decimal "multiplier", precision: 3, scale: 2, null: false
    t.integer "reference_seconds", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_difficulties_on_key", unique: true
    t.index ["position"], name: "index_difficulties_on_position", unique: true
    t.check_constraint "multiplier > 0 AND multiplier <= 5", name: "difficulties_multiplier_range"
    t.check_constraint "reference_seconds > 0", name: "difficulties_reference_seconds_positive"
  end

  create_table "games", force: :cascade do |t|
    t.integer "player_id", null: false
    t.integer "cryptic_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "started_at"
    t.datetime "solved_at"
    t.integer "attempts_count", default: 0, null: false
    t.integer "hints_used", default: 0, null: false
    t.integer "points"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cryptic_id"], name: "index_games_on_cryptic_id"
    t.index ["player_id", "cryptic_id"], name: "index_games_on_player_id_and_cryptic_id", unique: true
    t.index ["player_id"], name: "index_games_on_player_id"
    t.index ["player_id"], name: "index_games_one_unfinished_per_player", unique: true, where: "status IN ('pending', 'in_progress')"
    t.index ["status", "solved_at"], name: "index_games_on_status_and_solved_at"
    t.check_constraint "(status = 'pending') = (started_at IS NULL)", name: "games_started_at_matches_status"
    t.check_constraint "(status = 'solved') = (solved_at IS NOT NULL)", name: "games_solved_at_matches_status"
    t.check_constraint "(status IN ('pending', 'in_progress') AND points IS NULL) OR (status = 'solved' AND points >= 10) OR (status = 'surrendered' AND points = 0)", name: "games_points_match_status"
    t.check_constraint "attempts_count BETWEEN 0 AND 5", name: "games_attempts_range"
    t.check_constraint "hints_used BETWEEN 0 AND 4", name: "games_hints_range"
    t.check_constraint "solved_at IS NULL OR solved_at >= started_at", name: "games_solved_after_started"
    t.check_constraint "status <> 'in_progress' OR attempts_count < 5", name: "games_in_progress_has_attempts_left"
    t.check_constraint "status IN ('pending', 'in_progress', 'solved', 'surrendered')", name: "games_status_check"
  end

  create_table "players", force: :cascade do |t|
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.string "token", null: false
    t.boolean "blocked", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "streak_days", default: 0, null: false
    t.integer "best_streak_days", default: 0, null: false
    t.date "last_played_on"
    t.index ["normalized_name"], name: "index_players_on_normalized_name", unique: true
    t.index ["token"], name: "index_players_on_token", unique: true
    t.check_constraint "(last_played_on IS NULL) = (streak_days = 0)", name: "players_streak_matches_last_played"
    t.check_constraint "best_streak_days >= streak_days", name: "players_best_streak_at_least_current"
    t.check_constraint "date(last_played_on) IS last_played_on", name: "players_last_played_on_is_a_date"
    t.check_constraint "length(name) BETWEEN 3 AND 20", name: "players_name_length"
    t.check_constraint "name = trim(name)", name: "players_name_trimmed"
    t.check_constraint "streak_days >= 0", name: "players_streak_days_not_negative"
    t.check_constraint "typeof(streak_days) = 'integer' AND typeof(best_streak_days) = 'integer'", name: "players_streak_days_are_integers"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "settings", force: :cascade do |t|
    t.string "cryptics_source_url", null: false
    t.text "welcome_text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "leaderboard_reset_at"
    t.check_constraint "id = 1", name: "settings_single_row"
    t.check_constraint "leaderboard_reset_at IS NULL OR julianday(leaderboard_reset_at) IS NOT NULL", name: "settings_leaderboard_reset_at_is_a_datetime"
  end

  create_table "synchronizations", force: :cascade do |t|
    t.integer "user_id"
    t.string "status", null: false
    t.string "source_url", null: false
    t.string "version"
    t.integer "created_count", default: 0, null: false
    t.integer "updated_count", default: 0, null: false
    t.integer "deactivated_count", default: 0, null: false
    t.integer "rejected_count", default: 0, null: false
    t.json "rejections", default: [], null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_synchronizations_on_status"
    t.index ["user_id"], name: "index_synchronizations_on_user_id"
    t.check_constraint "created_count >= 0 AND updated_count >= 0 AND deactivated_count >= 0 AND rejected_count >= 0", name: "synchronizations_counts_not_negative"
    t.check_constraint "json_type(rejections) = 'array'", name: "synchronizations_rejections_is_array"
    t.check_constraint "status IN ('success', 'unchanged', 'failed')", name: "synchronizations_status_check"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "score_editor", null: false
    t.boolean "active", default: true, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "role IN ('admin', 'score_editor')", name: "users_role_check"
  end

  add_foreign_key "blocked_names", "players"
  add_foreign_key "cryptics", "cryptic_types"
  add_foreign_key "cryptics", "difficulties"
  add_foreign_key "daily_cryptics", "cryptics"
  add_foreign_key "games", "cryptics"
  add_foreign_key "games", "players"
  add_foreign_key "sessions", "users"
  add_foreign_key "synchronizations", "users"
end
