"""Built-in handles with explicitly modeled public parts and layout records."""

COMPONENT_PARTS = {
    kind: f'Layercake.{kind}Parts'
    for kind in (
        'AppWindow', 'BrowserWindow', 'Button', 'CallScreen', 'DeviceFrame', 'Dialog',
        'DonationAlert', 'KeyboardVisualizer', 'MetricCard', 'NumberDisplay',
        'RaidAlert', 'SplitPane', 'SubscriberAlert', 'Surface', 'TextOnPath', 'WordCloud',
    )
}

COMPONENT_LAYOUTS = {
    'Barcode': 'Layercake.BarcodeLayout',
    'BurningFuse': 'Layercake.BurningFuseLayout',
    'CallScreen': 'Layercake.ComponentDimensions',
    'DiceRoll': 'Layercake.DiceRollLayout',
    'DonationAlert': 'Layercake.ComponentDimensions',
    'GaltonBoard': 'Layercake.GaltonBoardLayout',
    'IsometricBlocks': 'Layercake.IsometricBlocksLayout',
    'KeyboardVisualizer': 'Layercake.KeyboardVisualizerLayout',
    'MechanicalOdometer': 'Layercake.ComponentDimensions',
    'RaidAlert': 'Layercake.ComponentDimensions',
    'StreamGoal': 'Layercake.ComponentDimensions',
    'SubscriberAlert': 'Layercake.ComponentDimensions',
    'VoiceNote': 'Layercake.VoiceNoteLayout',
}

# Shared runtime helpers install these methods outside their named builders.
COMPONENT_INHERITED_METHODS = {
    'Tabs': {'set_state': 'state', 'animate_to': 'stage,timing'},
    'Sidebar': {'set_state': 'state', 'animate_to': 'stage,timing'},
    'Menu': {'animate_to': 'stage,timing'},
    'Timeline': {'set_state': 'state', 'animate_to': 'stage,timing', 'animate': 'stage,timing'},
    'StepPath': {'set_state': 'state', 'animate_to': 'stage,timing', 'animate': 'stage,timing'},
}
