# Personalization Engine Implementation Design

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:writing-plans to turn this into a step-by-step implementation plan when ready.

**Goal:** Design a robust, professional-grade Personalization & Tracking Engine that moves beyond basic templates. The engine must generate reactive, goal-based macro and workout suggestions based on real user progress (weight stalls, adherence, difficulty) and provide rich observability into its decision-making via structured logs.

**Architecture:** A new Go package (`api/engine` or `personalization.go`) runs in the backend. It evaluates signals and surfaces *suggestions* (never auto-applied). The mobile app remains a thin consumer, polling for suggestions and returning accepted/rejected outcomes.

**Tech Stack:** Go (Backend), PostgreSQL (JSONB for logs), Flutter (Mobile UI consumer)

---

## 1. Mathematical Rules & Goal Targets (Refined Baseline)

These rules define the starting point and "steady state" of a plan, emphasizing percentage-based targets with safety floors.

### Muscle Gain (Lean Bulking Focus)
*   **Kcal Target:** `TDEE + 5-10%` (Typically +200-300 kcal/day). 
    *   *Exception:* Hardgainers, underweight users, or extreme activity scale up to +400-500 kcal.
*   **Protein:** `1.8g - 2.2g / kg` of body weight.
*   **Fats:** `20-25%` of total kcal.
*   **Carbs:** Remainder of calories (Biased toward peri-workout timing).
*   **Workout Focus:** Hypertrophy (6-12 rep ranges).
*   **Split:** 4-5 days (Upper/Lower or PPL).

### Weight Loss (Preservation Focus)
*   **Kcal Target:** `TDEE - 10-20%`. 
    *   *Guardrail:* Apply absolute safety floors (e.g., minimum 1200 kcal for women, 1500 kcal for men).
*   **Protein:** `2.0g - 2.4g / kg` of *target* body weight or lean body mass (to avoid over-prescribing protein for overweight individuals).
*   **Fats:** `25-30%` of total kcal (Satiety focus).
*   **Carbs:** Remainder of calories.
*   **Workout Focus:** Strength Retention + MetCon.
*   **Split:** 3-4 days (Full Body or Upper/Lower).

---

## 2. Reactive Triggers & Guardrails (Dynamic Personalization)

These logic blocks evaluate signals to generate surfacing suggestions.

*   **Weight Stall Signal (Requires rolling averages + minimum data points)**
    *   *Guardrails:* Require at least 3 weigh-ins over the 14-day window. Use 7-day rolling averages to smooth water weight/noise. Never suggest a deficit that breaches the absolute safety floor.
    *   *Muscle Gain:* If 7-day rolling average increases < 0.2% over 14 days AND nutrition adherence > 90% → **Suggest +5% kcal** (Carbs).
    *   *Weight Loss:* If 7-day rolling average decreases < 0.5% over 14 days AND nutrition adherence > 85% → **Suggest -5% kcal** OR **+15m cardio/session**.
*   **The Adherence Signal**
    *   If Protein target is missed by >15% for 3+ days in a rolling 7-day window → **Suggest "High-Protein Snack" notification** (e.g., "You're hitting calories but missing protein. Try adding Greek yogurt to breakfast.").
*   **The Workout Difficulty (RPE) Signal**
    *   If user logs RPE > 9 for >75% of compound sets over 2 weeks → **Suggest "Deload Week"** (Reduce volume by 30%, keep intensity).

---

## 3. Observability: `personalization_logs` JSON Schema

We will use a Postgres `JSONB` column named `decision_data` to store the logic trace on every evaluation. This is the source for the `/why` endpoint.

```json
{
  "log_id": "uuid",
  "user_id": 12345,
  "timestamp": "2026-05-20T14:30:00Z",
  "trigger": "daily_midnight_eval | weigh_in_event",
  "input_context": {
    "weight_kg": 85.5,
    "weight_trend_14d_pct": -0.05,
    "adherence_score_nutrition": 0.92,
    "adherence_score_workouts": 0.80,
    "current_tdee": 2800,
    "weigh_in_count_14d": 5
  },
  "rule_evaluations": [
    {
      "rule_name": "weight_loss_plateau_detector",
      "status": "triggered",
      "evidence": "14d trend (-0.05%) < threshold (-0.5%) AND adherence (0.92) > min (0.85) AND weigh_ins (5) >= min (3)",
      "recommendation": "increase_deficit"
    }
  ],
  "output_suggestions": [
    {
      "id": "sug_abc123",
      "type": "macro_adjustment",
      "title": "Break through your plateau",
      "body": "Your weight has stabilized. Would you like to adjust your calories to keep progress moving?",
      "payload": { "calories": -140, "carbs_g": -35 }
    }
  ]
}
```

---

## 4. Implementation Roadmap

### Phase 1: Quick Wins (The "Observable" Foundation)
1.  **Refactor Baseline Math**: Update `api/ai_plan.go` with the refined percentage-based targets, lean-mass protein scaling, and safety floors.
2.  **DB Schema**: Add `personalization_logs` (JSONB) and `personalization_suggestions` tables.
3.  **The Log helper**: Implement `logDecision()` in the backend to record every plan calculation context.
4.  **Why Endpoints**: Expose `GET /api/personalization/why/latest` and `GET /api/personalization/why/:plan_id` (auth-derived user scope) for developers to inspect the logic.

### Phase 2: Reactive Loops (The "AI" Engine)
1.  **Signal Extractors**: Build the Go logic to calculate rolling weight averages, weigh-in counts, and adherence percentages from the `nutrition_diary` table.
2.  **The Suggestion Endpoint**: Create `GET /api/personalization/suggestions` for the mobile app to poll.
3.  **The Feedback Endpoint**: Create `POST /api/personalization/suggestions/:id/outcome` to handle Accept/Reject.

### Phase 3: Long-Term (The "Pro" Experience)
1.  **Optimistic Local UI**: Enhance the "Analyze Food → calories remaining" flow with optimistic local updates while the backend reconciles the authoritative diary.
2.  **Recovery Integration**: Hook into HealthKit/Google Fit for Sleep/HRV-based intensity adjustments.
3.  **Meal-Swap Logic**: Suggest lower-fat dinners from the user's "Frequent Foods" list if they log a high-fat lunch.
