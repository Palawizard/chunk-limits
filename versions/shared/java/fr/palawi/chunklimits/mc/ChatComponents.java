package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.alert.AlertLine;
import net.minecraft.ChatFormatting;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.network.chat.Style;

/** Chat lines of the core as components. */
final class ChatComponents {
    private ChatComponents() {}

    /** The line with its colours, click actions and hovers. */
    static Component of(AlertLine line) {
        MutableComponent out = Component.empty();
        for (AlertLine.Part part : line.parts()) {
            Style style =
                    Style.EMPTY.withColor(ChatFormatting.valueOf(part.color().name()));
            if (part.click() != null) {
                style = style.withClickEvent(ChatEvents.click(part.click()));
            }
            if (part.hover() != null) {
                style = style.withHoverEvent(ChatEvents.hover(part.hover()));
            }
            out.append(Component.literal(part.text()).setStyle(style));
        }
        return out;
    }
}
