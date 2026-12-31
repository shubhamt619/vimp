package io.github.shubhamt619.vimp

import android.content.Context
import android.content.SharedPreferences

/** What the user last chose to add to a video, kept for next time. */
class BrandChoices(context: Context) {
    private val stored = context.getSharedPreferences("brand", Context.MODE_PRIVATE)

    fun load() = Choices(
        placement = stored.choice("placement", LogoPlacement.entries) ?: LogoPlacement.BOTTOM_RIGHT,
        size = stored.choice("size", LogoSize.entries) ?: LogoSize.X1,
        logo = stored.getBoolean("logo", true),
        intro = stored.getBoolean("intro", true),
        outro = stored.getBoolean("outro", true),
        scene = scene(),
    )

    /** Returns null until the user has set up the intro and outro. */
    private fun scene(): SceneStyle? {
        return SceneStyle(
            colour = stored.choice("sceneColour", SceneColour.entries) ?: return null,
            logoSize = stored.choice("sceneLogoSize", SceneLogoSize.entries) ?: return null,
            animation = stored.choice("sceneAnimation", SceneAnimation.entries) ?: return null,
            seconds = stored.getLong("sceneSeconds", 2),
        )
    }

    fun save(choices: Choices) = stored.edit()
        .putString("placement", choices.placement.name)
        .putString("size", choices.size.name)
        .putBoolean("logo", choices.logo)
        .putBoolean("intro", choices.intro)
        .putBoolean("outro", choices.outro)
        .apply {
            choices.scene?.let {
                putString("sceneColour", it.colour.name)
                putString("sceneLogoSize", it.logoSize.name)
                putString("sceneAnimation", it.animation.name)
                putLong("sceneSeconds", it.seconds)
            }
        }
        .apply()

    private fun <T : Enum<T>> SharedPreferences.choice(key: String, all: List<T>): T? =
        getString(key, null).let { name -> all.find { it.name == name } }
}
