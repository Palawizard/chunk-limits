package fr.palawi.chunklimits.mixin;

import com.mojang.brigadier.ParseResults;
import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Marks the entity adds made while a command runs: the commands of a player, the console, RCON and
 * command blocks all go through {@code performCommand} in 1.20.1. Datapack functions do not, see
 * {@link FunctionExecutionMixin}.
 */
@Mixin(Commands.class)
abstract class CommandExecutionMixin {
    @Inject(method = "performCommand", at = @At("HEAD"))
    private void chunklimits$enterCommand(
            ParseResults<CommandSourceStack> command, String text, CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.enterCommand();
    }

    @Inject(method = "performCommand", at = @At("RETURN"))
    private void chunklimits$exitCommand(
            ParseResults<CommandSourceStack> command, String text, CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.exitCommand();
    }
}
