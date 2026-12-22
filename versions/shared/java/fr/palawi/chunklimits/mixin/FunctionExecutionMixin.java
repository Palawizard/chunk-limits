package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.commands.CommandFunction;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.server.ServerFunctionManager;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Marks the entity adds made by a datapack function, whose commands do not go through {@code
 * Commands.performCommand} in 1.20.1: the tick and load functions, advancement rewards, and {@code
 * /function}.
 */
@Mixin(ServerFunctionManager.class)
abstract class FunctionExecutionMixin {
    @Inject(
            method = "execute(Lnet/minecraft/commands/CommandFunction;Lnet/minecraft/commands/CommandSourceStack;"
                    + "Lnet/minecraft/server/ServerFunctionManager$TraceCallbacks;)I",
            at = @At("HEAD"))
    private void chunklimits$enterFunction(
            CommandFunction function,
            CommandSourceStack source,
            ServerFunctionManager.TraceCallbacks trace,
            CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.enterCommand();
    }

    @Inject(
            method = "execute(Lnet/minecraft/commands/CommandFunction;Lnet/minecraft/commands/CommandSourceStack;"
                    + "Lnet/minecraft/server/ServerFunctionManager$TraceCallbacks;)I",
            at = @At("RETURN"))
    private void chunklimits$exitFunction(
            CommandFunction function,
            CommandSourceStack source,
            ServerFunctionManager.TraceCallbacks trace,
            CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.exitCommand();
    }
}
