package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.server.ServerFunctionManager;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Marks the entity adds made by a datapack function, whose commands do not go through {@code
 * Commands.performCommand} in 1.20.2: the tick and load functions, advancement rewards, and {@code
 * /function}. Marked once the macro is filled in, which throws when an argument is missing.
 */
@Mixin(ServerFunctionManager.class)
abstract class FunctionExecutionMixin {
    private static final String EXECUTE =
            "execute(Lnet/minecraft/commands/CommandFunction;Lnet/minecraft/commands/CommandSourceStack;"
                    + "Lnet/minecraft/server/ServerFunctionManager$TraceCallbacks;Lnet/minecraft/nbt/CompoundTag;)I";

    @Inject(
            method = EXECUTE,
            at =
                    @At(
                            value = "INVOKE",
                            target =
                                    "Lnet/minecraft/commands/CommandFunction;instantiate(Lnet/minecraft/nbt/CompoundTag;"
                                            + "Lcom/mojang/brigadier/CommandDispatcher;Lnet/minecraft/commands/CommandSourceStack;)"
                                            + "Lnet/minecraft/commands/CommandFunction;",
                            shift = At.Shift.AFTER))
    private void chunklimits$enterFunction(CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.enterCommand();
    }

    @Inject(method = EXECUTE, at = @At("RETURN"))
    private void chunklimits$exitFunction(CallbackInfoReturnable<Integer> cir) {
        EntityAdds.TRACKER.exitCommand();
    }
}
