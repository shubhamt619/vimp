package io.github.shubhamt619.vimp

import android.content.Context

/** What the user last chose to add to a video, kept for next time. */
class BrandChoices(context: Context) {
    private val stored = context.getSharedPreferences("brand", Context.MODE_PRIVATE)

    fun load() = Choices(
        placement = stored.getString("placement", null).let { name ->
            LogoPlacement.entries.find { it.name == name } ?: LogoPlacement.BOTTOM_RIGHT
        },
        logo = stored.getBoolean("logo", true),
        intro = stored.getBoolean("intro", true),
        outro = stored.getBoolean("outro", true),
    )

    fun save(choices: Choices) = stored.edit()
        .putString("placement", choices.placement.name)
        .putBoolean("logo", choices.logo)
        .putBoolean("intro", choices.intro)
        .putBoolean("outro", choices.outro)
        .apply()
}
