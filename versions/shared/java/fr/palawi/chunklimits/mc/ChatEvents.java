package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.alert.AlertLine;
import net.minecraft.network.chat.ClickEvent;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.HoverEvent;

/** The click and hover events of a chat line, which 1.21.5 made one class per action. */
final class ChatEvents {
    private ChatEvents() {}

    static ClickEvent click(AlertLine.Click click) {
        ClickEvent.Action action = switch (click.action()) {
            case RUN_COMMAND -> ClickEvent.Action.RUN_COMMAND;
            case COPY_TO_CLIPBOARD -> ClickEvent.Action.COPY_TO_CLIPBOARD;
        };
        return new ClickEvent(action, click.value());
    }

    static HoverEvent hover(String text) {
        return new HoverEvent(HoverEvent.Action.SHOW_TEXT, Component.literal(text));
    }
}
