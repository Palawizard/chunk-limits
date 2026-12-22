package fr.palawi.chunklimits.testmod.fabric.mixin;

import com.mojang.brigadier.CommandDispatcher;
import fr.palawi.chunklimits.testmod.CqTestCommands;
import fr.palawi.chunklimits.testmod.fabric.CqFakePlayer;
import net.minecraft.commands.CommandBuildContext;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import org.spongepowered.asm.mixin.Final;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(Commands.class)
abstract class CommandsTestMixin {
    @Shadow
    @Final
    private CommandDispatcher<CommandSourceStack> dispatcher;

    @Inject(method = "<init>", at = @At("TAIL"))
    private void cqtest$register(Commands.CommandSelection selection, CommandBuildContext context, CallbackInfo ci) {
        CqTestCommands.register(dispatcher, CqFakePlayer::create);
    }
}
