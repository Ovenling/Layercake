use super::*;
use std::rc::Rc;

pub(super) fn descriptor(kind: Kind) -> vk::DescriptorType {
    match kind {
        Kind::Uniform => vk::DescriptorType::UNIFORM_BUFFER,
        Kind::Storage => vk::DescriptorType::STORAGE_BUFFER,
        Kind::Sampled => vk::DescriptorType::SAMPLED_IMAGE,
        Kind::Image => vk::DescriptorType::STORAGE_IMAGE,
    }
}
pub(super) fn render_pass(d: &Context, wide: bool) -> Result<vk::RenderPass> {
    let attachments = [vk::AttachmentDescription::default()
        .format(if wide {
            vk::Format::R16G16B16A16_SFLOAT
        } else {
            vk::Format::B8G8R8A8_UNORM
        })
        .samples(vk::SampleCountFlags::TYPE_1)
        .load_op(vk::AttachmentLoadOp::CLEAR)
        .store_op(vk::AttachmentStoreOp::STORE)
        .initial_layout(vk::ImageLayout::UNDEFINED)
        .final_layout(vk::ImageLayout::SHADER_READ_ONLY_OPTIMAL)];
    let color = [vk::AttachmentReference::default()
        .attachment(0)
        .layout(vk::ImageLayout::COLOR_ATTACHMENT_OPTIMAL)];
    let subpasses = [vk::SubpassDescription::default()
        .pipeline_bind_point(vk::PipelineBindPoint::GRAPHICS)
        .color_attachments(&color)];
    let dependencies = [vk::SubpassDependency::default()
        .src_subpass(0)
        .dst_subpass(vk::SUBPASS_EXTERNAL)
        .src_stage_mask(vk::PipelineStageFlags::COLOR_ATTACHMENT_OUTPUT)
        .dst_stage_mask(
            vk::PipelineStageFlags::TRANSFER
                | vk::PipelineStageFlags::FRAGMENT_SHADER
                | vk::PipelineStageFlags::COMPUTE_SHADER,
        )
        .src_access_mask(vk::AccessFlags::COLOR_ATTACHMENT_WRITE)
        .dst_access_mask(vk::AccessFlags::TRANSFER_READ | vk::AccessFlags::SHADER_READ)];
    let info = vk::RenderPassCreateInfo::default()
        .attachments(&attachments)
        .subpasses(&subpasses)
        .dependencies(&dependencies);
    unsafe {
        d.create_render_pass(&info, None)
            .context("creating render pass")
    }
}
pub(super) struct Module {
    device: Rc<Context>,
    pub handle: vk::ShaderModule,
}
impl Module {
    pub fn new(device: Rc<Context>, words: &[u32]) -> Result<Self> {
        let info = vk::ShaderModuleCreateInfo::default().code(words);
        let handle = unsafe {
            device
                .create_shader_module(&info, None)
                .context("creating SPIR-V module")?
        };
        Ok(Self { device, handle })
    }
    fn stage(&self, stage: vk::ShaderStageFlags) -> vk::PipelineShaderStageCreateInfo<'static> {
        vk::PipelineShaderStageCreateInfo::default()
            .module(self.handle)
            .stage(stage)
            .name(c"main")
    }
}
impl Drop for Module {
    fn drop(&mut self) {
        unsafe { self.device.destroy_shader_module(self.handle, None) }
    }
}
pub(super) struct Pipeline {
    device: Rc<Context>,
    pub set: vk::DescriptorSetLayout,
    pub layout: vk::PipelineLayout,
    pub pipeline: vk::Pipeline,
}
impl Drop for Pipeline {
    fn drop(&mut self) {
        unsafe {
            self.device.destroy_pipeline(self.pipeline, None);
            self.device.destroy_pipeline_layout(self.layout, None);
            self.device.destroy_descriptor_set_layout(self.set, None)
        }
    }
}
impl Pipeline {
    pub fn new(
        device: Rc<Context>,
        program: &Program,
        vertex: &Module,
        target: vk::RenderPass,
    ) -> Result<Self> {
        let stage = if program.compute {
            vk::ShaderStageFlags::COMPUTE
        } else {
            vk::ShaderStageFlags::FRAGMENT
        };
        let fields: Vec<_> = program
            .layout
            .bindings
            .iter()
            .flat_map(|(&id, &kind)| {
                let field = vk::DescriptorSetLayoutBinding::default()
                    .binding(id)
                    .descriptor_type(descriptor(kind))
                    .descriptor_count(1)
                    .stage_flags(stage);
                std::iter::once(field).chain((kind == Kind::Sampled).then(|| {
                    field
                        .binding(id + compiler::SAMPLERS)
                        .descriptor_type(vk::DescriptorType::SAMPLER)
                }))
            })
            .collect();
        let info = vk::DescriptorSetLayoutCreateInfo::default().bindings(&fields);
        unsafe {
            let set = device
                .create_descriptor_set_layout(&info, None)
                .context("creating descriptor layout")?;
            let mut output = Self {
                device,
                set,
                layout: vk::PipelineLayout::null(),
                pipeline: vk::Pipeline::null(),
            };
            let d = &output.device;
            let sets = [set];
            let info = vk::PipelineLayoutCreateInfo::default().set_layouts(&sets);
            output.layout = d
                .create_pipeline_layout(&info, None)
                .context("creating pipeline layout")?;
            let module = Module::new(d.clone(), &program.words)?;
            let pipelines = if program.compute {
                let info = vk::ComputePipelineCreateInfo::default()
                    .layout(output.layout)
                    .stage(module.stage(stage));
                d.create_compute_pipelines(vk::PipelineCache::null(), &[info], None)
            } else {
                let stages = [
                    vertex.stage(vk::ShaderStageFlags::VERTEX),
                    module.stage(stage),
                ];
                let vertex_input = vk::PipelineVertexInputStateCreateInfo::default();
                let assembly = vk::PipelineInputAssemblyStateCreateInfo::default()
                    .topology(vk::PrimitiveTopology::TRIANGLE_LIST);
                let viewport = vk::PipelineViewportStateCreateInfo::default()
                    .viewport_count(1)
                    .scissor_count(1);
                let raster = vk::PipelineRasterizationStateCreateInfo::default()
                    .polygon_mode(vk::PolygonMode::FILL)
                    .cull_mode(vk::CullModeFlags::NONE)
                    .line_width(1.);
                let sample = vk::PipelineMultisampleStateCreateInfo::default()
                    .rasterization_samples(vk::SampleCountFlags::TYPE_1);
                let additive = program.additive();
                let dst = if additive {
                    vk::BlendFactor::ONE
                } else {
                    vk::BlendFactor::ONE_MINUS_SRC_ALPHA
                };
                let attachments = [vk::PipelineColorBlendAttachmentState::default()
                    .blend_enable(additive || program.source_over())
                    .src_color_blend_factor(vk::BlendFactor::ONE)
                    .dst_color_blend_factor(dst)
                    .src_alpha_blend_factor(vk::BlendFactor::ONE)
                    .dst_alpha_blend_factor(dst)
                    .color_write_mask(vk::ColorComponentFlags::RGBA)];
                let blend =
                    vk::PipelineColorBlendStateCreateInfo::default().attachments(&attachments);
                let dynamic = [vk::DynamicState::VIEWPORT, vk::DynamicState::SCISSOR];
                let variable =
                    vk::PipelineDynamicStateCreateInfo::default().dynamic_states(&dynamic);
                let info = vk::GraphicsPipelineCreateInfo::default()
                    .layout(output.layout)
                    .stages(&stages)
                    .render_pass(target)
                    .vertex_input_state(&vertex_input)
                    .input_assembly_state(&assembly)
                    .viewport_state(&viewport)
                    .rasterization_state(&raster)
                    .multisample_state(&sample)
                    .color_blend_state(&blend)
                    .dynamic_state(&variable);
                d.create_graphics_pipelines(vk::PipelineCache::null(), &[info], None)
            };
            output.pipeline = match pipelines {
                Ok(p) => p[0],
                Err((p, code)) => {
                    for handle in p {
                        d.destroy_pipeline(handle, None)
                    }
                    return Err(format!(
                        "Cannot create Vulkan pipeline for {}: {code}",
                        program.name
                    ));
                }
            };
            Ok(output)
        }
    }
}
