package fr.palawi.chunklimits.mixin;

import net.minecraft.world.entity.decoration.ItemFrame;
import net.minecraft.world.item.ItemStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.gen.Accessor;
import org.spongepowered.asm.mixin.gen.Invoker;

@Mixin(ItemFrame.class)
public interface ItemFrameInvoker {
    @Accessor("fixed")
    boolean chunklimits$fixed();

    @Accessor("dropChance")
    float chunklimits$dropChance();

    @Invoker("removeFramedMap")
    void chunklimits$removeFramedMap(ItemStack item);
}
