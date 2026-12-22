package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.alert.AlertLine;
import net.minecraft.ChatFormatting;
import net.minecraft.network.chat.ClickEvent;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.HoverEvent;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.network.chat.Style;

/** Chat lines of the core as components; one copy per version that changes their events. */
final class ChatComponents {
    private ChatComponents() {}

    /** The line with its colours, click actions and hovers. */
    static Component of(AlertLine line) {
        MutableComponent out = Component.empty();
        for (AlertLine.Part part : line.parts()) {
            Style style =
                    Style.EMPTY.withColor(ChatFormatting.valueOf(part.color().name()));
            if (part.click() != null) {
                String value = part.click().value();
                ClickEvent click = switch (part.click().action()) {
                    case RUN_COMMAND -> new ClickEvent.RunCommand(value);
                    case COPY_TO_CLIPBOARD -> new ClickEvent.CopyToClipboard(value);
                };
                style = style.withClickEvent(click);
            }
            if (part.hover() != null) {
                style = style.withHoverEvent(new HoverEvent.ShowText(Component.literal(part.hover())));
            }
            out.append(Component.literal(part.text()).setStyle(style));
        }
        return out;
    }
}
